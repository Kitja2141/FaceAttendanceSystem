import queue
import threading
import time
from datetime import datetime
from collections import defaultdict, Counter
import os
from flask import Flask, request, jsonify
import cv2
import numpy as np

from deepface import DeepFace
from sklearn.neighbors import NearestNeighbors

import firebase_admin
from firebase_admin import credentials, db
import os
from dotenv import load_dotenv
from pathlib import Path

load_dotenv(dotenv_path=Path(__file__).with_name(".env"))

FIREBASE_KEY_FILE = os.getenv("FIREBASE_KEY_FILE")
FIREBASE_DB_URL = os.getenv("FIREBASE_DB_URL")

SIM_THRESHOLD = 0.6

COOLDOWN_AFTER_SUCCESS = 3  
last_success_time = None
last_success_student = None

app = Flask(__name__)

firebase_admin.initialize_app(
    credentials.Certificate(FIREBASE_KEY_FILE),
    {"databaseURL": FIREBASE_DB_URL}
)

is_checking = False
current_subject = None
current_late = None

active_sessions = {}
sessions_lock = threading.Lock()
processing_lock = threading.Lock()

detection_history = {}


def load_embeddings(subject_id, sec_id, year, semester):
    ref = db.reference(f"subject/{year}/{semester}/{subject_id}/{sec_id}/students")
    data = ref.get()
    if not data:
        return False

    embs, ids = [], []
    for sid, info in data.items():
        emb = info.get("mean_embedding")
        if emb:
            embs.append(np.array(emb, np.float32))
            ids.append(sid)

    if not embs:
        return False

    mat = np.vstack(embs)
    mat /= np.linalg.norm(mat, axis=1, keepdims=True)
    NN_INDEX = NearestNeighbors(n_neighbors=1, metric="cosine").fit(mat)

    print('load embedding')
    return {
        "NN_INDEX": NN_INDEX,
        "NN_IDS":ids,
        "EMB_MATRIX":mat
    }


def build_embedding(face):
    reps = DeepFace.represent(
        img_path=face,
        model_name="ArcFace",
        detector_backend="retinaface",
        enforce_detection=True,
        align=True
    )
    emb = np.array(reps[0]["embedding"], np.float32)
    emb /= np.linalg.norm(emb)
    return emb


def find_best_match_nn(emb,NN_INDEX,NN_IDS):
    dist, idx = NN_INDEX.kneighbors(emb.reshape(1, -1))
    sim = 1 - dist[0][0]
    print(f"SIMILARITY = {sim} NEAR {NN_IDS[int(idx[0][0])]}")

    if sim < SIM_THRESHOLD:
        return None, sim
    return NN_IDS[idx[0][0]], sim

def mark_absent_students(subject_id, sec_id, year, semester):
    today = datetime.now().strftime("%Y-%m-%d")

    students_ref = db.reference(f"subject/{year}/{semester}/{subject_id}/{sec_id}/students")
    attendance_ref = db.reference(f"subject/{year}/{semester}/{subject_id}/{sec_id}/attendanceHistory/{today}")

    students = students_ref.get()
    attendance = attendance_ref.get() or {}

    if not students:
        print("No students found")
        return

    for sid in students.keys():

        if sid not in attendance:
            status = "absent"

            attendance_ref.child(sid).update({
                "status": status
            })

            student_history_ref = db.reference(
                f"students/{sid}/subjects/{year}/{semester}/{subject_id}/{sec_id}/attendanceHistory/{today}"
            )

            student_history_ref.update({
                "status": status
            })
    
@app.route("/start_check", methods=["POST"])
def start_check():
    device_id = request.json.get("device_id")
    subject_id = request.json.get("subject_id")
    sec_id = request.json.get("sec_id") 
    year = request.json.get("year")
    semester = request.json.get("semester")
    today = datetime.now().strftime("%Y-%m-%d")
    late = request.json.get("late")
    
    if not all([device_id, subject_id, sec_id, year, semester]):
        return jsonify({"error": "Missing parameters"}), 400

    db.reference(
        f"subject/{year}/{semester}/{subject_id}/{sec_id}/attendanceHistory/{today}"
    ).update({
        "status": "on-going"
    })
    
    with sessions_lock:
        if device_id in active_sessions:
            return jsonify({"error": f"Session already running for device {device_id}"}), 400
       
        embedding_data = load_embeddings(subject_id, sec_id, year, semester)
        if not embedding_data:
            return jsonify({"error": f"Could not load embeddings for subject {subject_id} sec {sec_id}"}), 400
        
        active_sessions[device_id] = {
            "subject_id": subject_id,
            "sec_id": sec_id,
            "year":year,
            "semester":semester,
            "late_time": datetime.strptime(late, "%H:%M").time() if late else None,
            "NN_INDEX": embedding_data["NN_INDEX"],
            "NN_IDS": embedding_data["NN_IDS"],
            "last_success_student": None,
            "last_success_time": 0,
            "frame_buffer": []
        }
        
    print(f"Started checking for subject: {subject_id} Sec: {sec_id}")
    return jsonify({"status": "started"})


@app.route("/stop_check", methods=["POST"])
def stop_check():
    device_id = request.json.get("device_id")
    if not device_id:
        return jsonify({"error": "no device_id"}), 400

    with sessions_lock:
        if device_id in active_sessions:
            del active_sessions[device_id]
            print(f"[{device_id}] Stopped checking.")
            return jsonify({"status": "stopped", "device_id": device_id})
        else:
            return jsonify({"status": "not_running", "device_id": device_id})


@app.route("/frame", methods=["POST"])
def frame():
    device_id = request.form.get("device_id")
    if not device_id:
        return jsonify({"error": "no device_id"}), 400
    
    if device_id not in active_sessions:
        print(f"[{device_id}] Received frame but not in checking state.")
        return jsonify({"status": "idle"})
    
    session = active_sessions[device_id]

    if not processing_lock.acquire(blocking=False):
        return jsonify({"status": "busy"})
    
    try:
        files = request.files.getlist("images")
        
        embeddings = []
        for file in files:
            img_bytes = file.read()
            img = cv2.imdecode(
                np.frombuffer(img_bytes, np.uint8),
                cv2.IMREAD_COLOR
            )
            try:
                emb = build_embedding(img)
                embeddings.append(emb)
            except:
                continue

        if not embeddings:
            return jsonify({"status": "unstable"})

        embeddings = np.stack(embeddings, axis=0)
        mean_emb = np.mean(embeddings, axis=0)
        mean_emb /= np.linalg.norm(mean_emb)


        sid, sim = find_best_match_nn(mean_emb,session["NN_INDEX"], session["NN_IDS"])
            
        if sid:
            print(f"ใกล้เคียง : {sid} ความเหมือน : {sim}")

        if sim < SIM_THRESHOLD:
            return jsonify({
                "status": "unstable",
                "candidate": sid,
                "avg_sim": sim
            })

        today = datetime.now().strftime("%Y-%m-%d")
        timestamp = datetime.now().isoformat()

        current_subject = session["subject_id"]
        sec_id = session["sec_id"] 
        year = session["year"]
        semester = session["semester"]
        
        std_ref = db.reference(f"subject/{year}/{semester}/{current_subject}/{sec_id}/students/{sid}")
        std_data = std_ref.get()
        att_ref = db.reference(f"subject/{year}/{semester}/{current_subject}/{sec_id}/attendanceHistory/{today}/{sid}")
        already_checked_in = att_ref.get() is not None
        
        name = std_data["firstName"]+" "+std_data["lastName"] if std_data else "Unknown"
        
        if already_checked_in:
            print(name)
            return jsonify({
            "status": "candidate_has_check",
            "name": name,
            "student_id": sid,
            "similarity": sim,
            "timestamp": timestamp
        })
        else:
            print(name)
            return jsonify({
                "status": "candidate",
                "name": name,
                "student_id": sid,
                "similarity": sim,
                "timestamp": timestamp
            })

    except Exception as e:
        import traceback
        traceback.print_exc()
        return jsonify({"error": str(e)}), 500

    finally:
        processing_lock.release()
        
@app.route("/confirm", methods=["POST"])
def confirm():
    device_id = request.json.get("device_id")
    sid = request.json.get("student_id")
    sim = request.json.get("similarity")

    if not all([device_id, sid, sim]):
        return jsonify({"error": "Missing device_id, student_id, or similarity"}), 400
    
    if device_id not in active_sessions:
        return jsonify({"error": f"No active session for device {device_id}"}), 400

    timestamp = datetime.now().isoformat()
    today = datetime.now().strftime("%Y-%m-%d")
    
    session = active_sessions[device_id]
    current_subject = session["subject_id"]
    sec_id = session["sec_id"] 
    current_late = session["late_time"]
    year = session["year"]
    semester = session["semester"]
    
    std_ref = db.reference(f"subject/{year}/{semester}/{current_subject}/{sec_id}/students/{sid}")
    std_data = std_ref.get()
    att_ref = db.reference(f"subject/{year}/{semester}/{current_subject}/{sec_id}/attendanceHistory/{today}/{sid}")
    att_std_ref = db.reference(f"students/{sid}/subjects/{year}/{semester}/{current_subject}/{sec_id}/attendanceHistory/{today}/")
    already_checked_in = att_ref.get() is not None
    
    if std_data is None:
        return jsonify({"status": "who", "student_id": sid, "name": "Unknown"})
        
    name = std_data["firstName"]+" "+std_data["lastName"]
    status = std_data.get("status", "normal")
    
    if status != 'normal' :
        return jsonify({"status": "withDraw","student_id": sid,"name": name,})
        
    if already_checked_in:
        att_ref.update({
            "out": timestamp,
        })
        att_std_ref.update({
            "out": timestamp,
        })
        return jsonify({"status": "checkOut",
                        "student_id": sid,
                        "name": name,})
    else :
        nowTime = datetime.now().time()
        if current_late and nowTime <= current_late:
            attendance_status = "present"
        elif not current_late:
            attendance_status = "present"
        else:
            attendance_status = "late"
            
        att_ref.update({
            "score": sim,
            "in": timestamp,
            "status": attendance_status
        })
        att_std_ref.update({
            "score": sim,
            "in": timestamp,
            "status": attendance_status
        })

        session['last_success_time'] = time.time()
        session['last_success_student'] = sid
        return jsonify({"status": attendance_status,"student_id": sid,"name": name,})

@app.route("/manualCheck", methods=["POST"])
def manualCheckAttendance():
    sid = request.json.get("student_id")
    device_id = request.json.get("device_id")
    
    if not all([device_id, sid]):
        return jsonify({"error": "Missing device_id or student_id"}), 400
    
    if device_id not in active_sessions:
        return jsonify({"error": f"No active session for device {device_id}"}), 400

    timestamp = datetime.now().isoformat()
    today = datetime.now().strftime("%Y-%m-%d")
    
    session = active_sessions[device_id]
    current_subject = session["subject_id"]
    sec_id = session["sec_id"] 
    current_late = session["late_time"]
    year = session["year"]
    semester = session["semester"]
    
    std_ref = db.reference(f"subject/{year}/{semester}/{current_subject}/{sec_id}/students/{sid}")
    std_data = std_ref.get()
    
    if std_data is None:
        return jsonify({"status": "who", "student_id": sid, "name": "Unknown"})
        
    name = std_data["firstName"]+" "+std_data["lastName"]
    
    att_ref = db.reference(f"subject/{year}/{semester}/{current_subject}/{sec_id}/attendanceHistory/{today}/{sid}")
    att_std_ref = db.reference(f"students/{sid}/subjects/{year}/{semester}/{current_subject}/{sec_id}/attendanceHistory/{today}")

    already_checked_in = att_ref.get() is not None

    status = std_data.get("status", "normal")
    if status != 'normal' :
        return jsonify({"status": "withDraw","student_id": sid,"name": name,})
        
    if already_checked_in:
        att_ref.update({
            "out": timestamp,
        })
        att_std_ref.update({
            "out": timestamp,
        })
        return jsonify({"status": "checkOut","student_id": sid,"name": name,})
    else :
        nowTime = datetime.now().time()
        if current_late and nowTime <= current_late:
            attendance_status = "present"
        elif not current_late:
            attendance_status = "present"
        else:
            attendance_status = "late"
            
        att_ref.update({
            "score": "manual Check In",
            "in": timestamp,
            "status": attendance_status
        })
        att_std_ref.update({
            "score": "manual Check In",
            "in": timestamp,
            "status": attendance_status
        })

        session['last_success_time'] = time.time()
        session['last_success_student'] = sid
        return jsonify({"status": attendance_status,"student_id": sid,"name": name,})
        
@app.route("/end_class", methods=["POST"])
def end_class():

    subject_id = request.json.get("subject_id")
    sec_id = request.json.get("sec_id")
    year = request.json.get("year")
    semester = request.json.get("semester")

    if not all([subject_id, sec_id, year, semester]):
        return jsonify({"error": "missing parameters"}), 400

    today = datetime.now().strftime("%Y-%m-%d")

    mark_absent_students(subject_id, sec_id, year, semester)

    db.reference(
        f"subject/{year}/{semester}/{subject_id}/{sec_id}/attendanceHistory/{today}"
    ).update({"status": "close"})

    return jsonify({"status": "closed"})

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5111, threaded=True,use_reloader=False)