
from flask import Flask, request, jsonify
from deepface import DeepFace
import cv2
import numpy as np
import threading
from sklearn.neighbors import NearestNeighbors
import firebase_admin
from firebase_admin import credentials, db
import logging
import os
import time
from datetime import datetime
import os
from dotenv import load_dotenv
from pathlib import Path

import mediapipe as mp

app = Flask(__name__)
load_dotenv(dotenv_path=Path(__file__).with_name(".env"))

FIREBASE_KEY_FILE = os.getenv("FIREBASE_KEY_FILE")
FIREBASE_DB_URL = os.getenv("FIREBASE_DB_URL")

if not firebase_admin._apps:
    firebase_admin.initialize_app(
        credentials.Certificate(FIREBASE_KEY_FILE),
        {"databaseURL": FIREBASE_DB_URL}
    )

EMBED_MATRIX = None
EMBED_IDS = []
NN = None
data_lock = threading.Lock()
threshold = 0.62
minimum_th = 0.65
gap = 0.2

FACE_MESH = mp.solutions.face_mesh.FaceMesh(
    static_image_mode=False,
    max_num_faces=1,
    refine_landmarks=True
)

def load_embeddings():
    global EMBED_MATRIX, EMBED_IDS, NN

    ref = db.reference("students")
    data = ref.get()

    if not data:
        EMBED_MATRIX, EMBED_IDS, NN = None, [], None
        return

    embs, ids = [], []

    for sid, info in data.items():
        emb = info.get("mean_embedding")
        if emb:
            embs.append(np.array(emb, dtype=np.float32))
            ids.append(sid)

    if len(embs) == 0:
        EMBED_MATRIX, EMBED_IDS, NN = None, [], None
        return

    EMBED_MATRIX = np.vstack(embs)
    EMBED_IDS = ids

    NN = NearestNeighbors(n_neighbors=1, metric="cosine")
    NN.fit(EMBED_MATRIX)

    print(f"Loaded {len(EMBED_IDS)} embeddings.")

def knn_search(emb, top_k=2):
    distances, indices = NN.kneighbors([emb], n_neighbors=top_k)

    results = []
    for d, idx in zip(distances[0], indices[0]):
        similarity = 1 - d  # cosine similarity
        results.append((EMBED_IDS[idx], similarity))

    return results

def firebase_listener(event):
    print("Change detected in Firebase!")
    load_embeddings()

def start_listener():
    db.reference('students').listen(firebase_listener)

@app.route("/embedding_video", methods=["POST"])
def get_embedding_from_video():
    file = request.files.get("video", None)
    if file is None:
        return jsonify({"error": "No video provided"}), 200

    file_bytes = np.frombuffer(file.read(), np.uint8)
    if file_bytes.size == 0:
        return jsonify({"error": "ไฟล์วิดีโอที่ส่งมาว่างเปล่า"}), 400

    tmp_path = "temp_video.mp4"
    with open(tmp_path, "wb") as f:
        f.write(file_bytes)

    cap = cv2.VideoCapture(tmp_path)
    if not cap.isOpened():
        os.remove(tmp_path)
        return jsonify({"error": "ไม่สามารถเปิดไฟล์วิดีโอได้"}), 400

    candidate_frames = []
    frame_index = 0
    total_frames = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
    print(f"Total frames: {total_frames}")

    try:
        while True:
            ret, frame = cap.read()
            if not ret or frame is None:
                break
            
            frame_index += 1
            if frame_index % 7 != 0:   #เก็บทุกๆ 7 เฟรม
                continue
            
            rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
            total_frames = int(cap.get(cv2.CAP_PROP_FRAME_COUNT))
            print(f"Processing frame {frame_index}/{total_frames}, shape: {frame.shape}")

            try:
                reps = DeepFace.extract_faces(
                img_path=frame,
                detector_backend="retinaface",
                enforce_detection=False
                )
            except Exception as e:
                print(f"Face extraction failed at frame {frame_index}: {e}")
                continue

            if not reps:
                continue


            if reps:
                logging.info(f"Face detected at frame {frame_index}")
            else:
                logging.info(f"No face at frame {frame_index}")

            info = reps[0]
            facial_area = info.get("facial_area", None)
            if facial_area is None:
                continue

            x, y, w, h = facial_area["x"], facial_area["y"], facial_area["w"], facial_area["h"]

            frame_h, frame_w = frame.shape[:2]
            face_size = w * h
            face_cx = x + w / 2
            face_cy = y + h / 2

            center_x = frame_w / 2
            center_y = frame_h / 2

            dist_center = np.sqrt((face_cx - center_x)**2 + (face_cy - center_y)**2)

            score = (face_size / (frame_w * frame_h)) - 0.002 * dist_center

            candidate_frames.append((frame.copy(), score))

        cap.release()
        try:
            os.remove(tmp_path)
        except Exception:
            pass

        if not candidate_frames:
            return jsonify({"error": "ไม่พบใบหน้าในวิดีโอ"}), 422

        candidate_frames.sort(key=lambda x: x[1], reverse=True)
        top_k = 5
        best_frames = [f for f, s in candidate_frames[:top_k]]

        arcface_embeddings = []

        for img in best_frames:
            try:
                reps = DeepFace.represent(
                    img_path=img,
                    model_name="ArcFace",
                    detector_backend="retinaface",
                    align=True,
                    enforce_detection=True
                )
                emb = np.array(reps[0]["embedding"], dtype=np.float32)
                arc_norm = np.linalg.norm(emb)
                if arc_norm > 0:
                    emb = emb / arc_norm
                    arcface_embeddings.append(emb)
            except Exception:
                continue

        if not arcface_embeddings:
            return jsonify({"error": "ไม่สามารถสร้างembeddingใบหน้าจากภาพได้"}), 400

        arcface_embeddings = np.stack(arcface_embeddings, axis=0)
        arc_mean = np.mean(arcface_embeddings, axis=0)
        arc_mean /= np.linalg.norm(arc_mean)

        with data_lock:
            if NN is not None and EMBED_MATRIX is not None and EMBED_IDS:
                matches = knn_search(arc_mean, top_k=3)
                best_id, best_sim = matches[0]
                second_id, second_sim = matches[1]
                print(f"Nearest {best_id} similarity: {best_sim:.4f}")
                logging.info(f"Nearest neighbor similarity: {best_sim:.4f}")

                if best_sim >= threshold and (best_sim >= minimum_th and (best_sim - second_sim) >= gap):
                    print(f"Duplicate face detected.: {best_id} (Similarity: {best_sim:.4f})")
                    print(f"2.: {second_id} (Similarity: {second_sim:.4f})")
                    logging.info(f"Duplicate face detected.: {best_id} (Similarity: {best_sim:.4f})")
                    return jsonify({
                        "duplicate": True,
                        "studentId": best_id,
                        "similarity": float(best_sim)
                    }), 200

        final_embeddings = arcface_embeddings.tolist()
        return jsonify({
            "duplicate": False,
            "embeddings": final_embeddings,
            "mean_embedding": arc_mean.tolist()
        }), 200

    except Exception as e:
        logging.error(f"Error processing video: {e}")
        return jsonify({"error": "เกิดข้อผิดพลาดระหว่างประมวลผลวิดีโอ"}), 500
    
if __name__ == "__main__":
    load_embeddings()
    listener_thread = threading.Thread(target=start_listener, daemon=True)
    listener_thread.start()
    app.run(host="0.0.0.0", port=5001, debug=False)