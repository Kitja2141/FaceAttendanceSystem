# firebase_admin_init.py
import firebase_admin
from firebase_admin import credentials, auth, db
from flask import Flask, request, jsonify
import jwt
import datetime
import os
import bcrypt 
from dotenv import load_dotenv
from pathlib import Path
import math
import asyncio
import random
import secrets
import time
import smtplib
from email.mime.text import MIMEText

load_dotenv(dotenv_path=Path(__file__).with_name(".env"))

SECRET_KEY = os.getenv("SECRET_KEY")
if not SECRET_KEY:
    raise RuntimeError("SECRET_KEY is not set (put it in backend/.env)")

FIREBASE_KEY_FILE = os.getenv("FIREBASE_KEY_FILE")
FIREBASE_DB_URL = os.getenv("FIREBASE_DB_URL")

from flask import Flask, request, jsonify

app = Flask(__name__)

if not firebase_admin._apps:
    firebase_admin.initialize_app(
        credentials.Certificate(FIREBASE_KEY_FILE),
        {"databaseURL": FIREBASE_DB_URL}
    )

dataStudent = None
dataTeacher = None
dataAdmin = None
reset_tokens = {}
otp_store = {}

"""Hash password"""
def hash_password(password):
    salt = bcrypt.gensalt()
    hashed = bcrypt.hashpw(password.encode('utf-8'), salt)
    return hashed.decode('utf-8')

def verify_password(plain_password, hashed_password):
    """ตรวจสอบ password กับ hash ที่เก็บไว้"""
    try:
        return bcrypt.checkpw(
            plain_password.encode('utf-8'), 
            hashed_password.encode('utf-8')
        )
    except:
        return False
      
def verify_token():
    auth_header = request.headers.get("Authorization")
    if not auth_header:
        return None
    token = auth_header.split(" ")[1]
    try:
        return jwt.decode(token, SECRET_KEY, algorithms=["HS256"])
    except:
        return None

import requests
        
def send_otp_email(receiver_email, otp):

    sender = os.getenv("EMAIL_USER")
    password = os.getenv("EMAIL_PASS")
    """ print(sender)
    print(password) """

    msg = MIMEText(f"Your OTP code is: {otp}")
    msg["Subject"] = "OTP"
    msg["From"] = sender
    msg["To"] = receiver_email

    try:
        server = smtplib.SMTP("smtp.gmail.com", 587)
        server.starttls()
        server.login(sender, password)
        server.sendmail(sender, receiver_email, msg.as_string())
        server.quit()

        return True
    except Exception as e:
        print("Email error:", e)
        return False
    
@app.route("/register", methods=["POST"])
def register():
    data = request.json
    
    studentId = data.get("studentId")
    password = data.get("password")
    firstName = data.get("firstName")
    lastName = data.get("lastName")
    email = data.get("email")
    embedding = data.get("embedding")
    mean_embedding = data.get("mean_embedding")
    
    if not all([studentId, password, firstName, lastName, email]):
        return jsonify({"status": "missing_fields"}), 400
    
    existing_user = db.reference(f'students/{studentId}').get()
    if existing_user:
        return jsonify({"status": "user_exists"}), 409
    
    hashed_password = hash_password(password)

    user_data = {
        "studentId": studentId,
        "password": hashed_password,
        "firstName": firstName,
        "lastName": lastName,
        "email": email,
        "role": "student",
        "embedding": embedding,
        "mean_embedding": mean_embedding,
        "createdAt": datetime.datetime.utcnow().isoformat()
    }

    db.reference(f'students/{studentId}').set(user_data)

    return jsonify({"status": "success"}), 200

  
@app.route("/login", methods = ["POST"])
def login():
  
  userId = request.json.get("userId")
  password = request.json.get("password")
  
  if(len(userId) == 9):
    path = f"students/{userId}"
  elif(len(userId) == 5):
    path = f"teacher/{userId}"
  elif(len(userId) == 3):
    path = f"admin/{userId}"
  else:
    return jsonify({"status": "not found"}), 400
  
  user = db.reference(path).get()
  
  if not user:
    return jsonify({ "status": "not found"}), 404

  if not verify_password(password, user["password"]):
    return jsonify({"status": "wrong_password"}), 401
  
  payload = {
    "userId": userId,
    "role": user["role"],
    "exp": datetime.datetime.utcnow() + datetime.timedelta(hours=8)
  }

  token = jwt.encode(payload, SECRET_KEY, algorithm="HS256")

  if user["role"] == "student":
      response_user = {
          "studentId": user.get("studentId"),
          "firstName": user.get("firstName"),
          "lastName": user.get("lastName"),
          "role": user["role"],
          "email": user.get("email"),
          "embedding": user.get("embedding"),
          "mean_embedding": user.get("mean_embedding")
      }
  elif user["role"] == "teacher":
      response_user = {
          "teacherId": user.get("teacherId"),
          "firstName": user.get("firstName"),
          "lastName": user.get("lastName"),
          "role": user["role"],
          "email": user.get("email"),
      }
  elif user["role"] == "admin":
      response_user = {
          "adminId": user.get("adminId"),
          "firstName": user.get("firstName"),
          "lastName": user.get("lastName"),
          "role": user["role"],
          "email": user.get("email"),
      }
  print(user["role"])
  return jsonify({
        "token": token,
        "status": "success",
        "role": user["role"],
        "userId": userId,
        "userData": response_user
    })

@app.route("/request-otp", methods=["POST"])
def request_otp():
    try:
        auth_header = request.headers.get("Authorization")
        data = request.json
        otp_type = data.get("type", "reset_password")

        if otp_type == "reset_password":
            userId = data.get("userId")
            if not userId:
                return jsonify({"status": "error", "message": "กรุณาระบุ userId"}), 400

            if len(userId) == 9:
                path = f"students/{userId}"
            elif len(userId) == 5:
                path = f"teacher/{userId}"
            elif len(userId) == 3:
                path = f"admin/{userId}"
            else:
                return jsonify({"status": "error", "message": "รูปแบบ userId ไม่ถูกต้อง"}), 400

            user = db.reference(path).get()

            if not user:
                return jsonify({"status": "error", "message": "ไม่พบผู้ใช้"}), 404

            email = user.get("email")

            if not email:
                return jsonify({"status": "error", "message": "ไม่พบ email"}), 400
            
        elif otp_type in ("change_email_old", "change_email_new"):
            if not auth_header:
                return jsonify({"status": "unauthorized"}), 401

            token = auth_header.split(" ")[1]
            try:
                decoded = jwt.decode(token, SECRET_KEY, algorithms=["HS256"])
            except Exception:
                return jsonify({"status": "unauthorized"}), 401

            userId = decoded["userId"]

            if len(userId) == 9:
                path = f"students/{userId}"
            elif len(userId) == 5:
                path = f"teacher/{userId}"
            elif len(userId) == 3:
                path = f"admin/{userId}"
            else:
                return jsonify({"status": "error"}), 400

            user = db.reference(path).get()
            if not user:
                return jsonify({"status": "error",
                                "message": "ไม่พบผู้ใช้"}), 404

            if otp_type == "change_email_old":
                email = user.get("email")
                print(f'oldEmail : {email}')
            else:
                email = data.get("newEmail")
                print(f'newEmail : {email}')
                if not email:
                    return jsonify({"status": "error",
                                    "message": "กรุณาระบุ newEmail"}), 400

        else:
            return jsonify({"status": "error",
                            "message": "type ไม่ถูกต้อง"}), 400
            
        otp_code = str(random.randint(100000, 999999))

        reset_token = secrets.token_urlsafe(32)

        reset_tokens[userId] = {
            "type": otp_type,
            "token": reset_token,
            "otp": otp_code,
            "expires": time.time() + 600,  
            "user_id": userId,
            "newEmail": data.get("newEmail"),
        }

        email_sent = send_otp_email(email, otp_code)

        if not email_sent:
            return jsonify({"status": "error", "message": "ไม่สามารถส่งอีเมลได้"}), 500

        return jsonify({
            "status": "success",
            "message": "ส่ง OTP เรียบร้อยแล้ว",
            "email": email,
            "userId": userId,
        }), 200

    except Exception as e:
        print(f"Error in request_password_reset: {e}")
        return jsonify({"status": "error", "message": "เกิดข้อผิดพลาดในระบบ"}), 500

@app.route("/verify-otp", methods=["POST"])
def verify_otp():
    try:
        auth_header = request.headers.get("Authorization")
        data = request.json
        otp = data.get("otp")

        if auth_header:
            token = auth_header.split(" ")[1]
            try:
                decoded = jwt.decode(token, SECRET_KEY, algorithms=["HS256"])
                userId  = decoded["userId"]
            except Exception:
                return jsonify({"status": "unauthorized"}), 401
        else:
            userId = data.get("userId")

        if not userId or not otp:
            return jsonify({"status": "error",
                            "message": "ข้อมูลไม่ครบ"}), 400

        token_data = reset_tokens.get(userId)

        if not token_data:
            return jsonify({"status": "error",
                            "message": "ไม่พบคำขอ OTP"}), 400

        if time.time() > token_data["expires"]:
            del reset_tokens[userId]
            return jsonify({"status": "error",
                            "message": "OTP หมดอายุแล้ว"}), 400

        if otp != token_data["otp"]:
            return jsonify({"status": "error",
                            "message": "OTP ไม่ถูกต้อง"}), 400

        return jsonify({
            "status":     "success",
            "resetToken": token_data["token"],
        }), 200

    except Exception as e:
        print("verify_otp error:", e)
        return jsonify({"status": "error",
                        "message": "เกิดข้อผิดพลาดในระบบ"}), 500

@app.route("/change-email", methods=["POST"])
def change_email():
    decoded = verify_token()
    if not decoded:
        return jsonify({"status": "unauthorized"}), 401

    userId = decoded["userId"]

    token_data = reset_tokens.get(userId)
    if not token_data:
        return jsonify({"status": "error",
                        "message": "ไม่พบคำขอ OTP"}), 400

    if token_data.get("type") != "change_email_new":
        return jsonify({"status": "error",
                        "message": "OTP ประเภทไม่ถูกต้อง"}), 400

    newEmail = token_data.get("newEmail")
    if not newEmail:
        return jsonify({"status": "error",
                        "message": "ไม่พบ newEmail"}), 400

    if len(userId) == 9:
        path = f"students/{userId}"
    elif len(userId) == 5:
        path = f"teacher/{userId}"
    elif len(userId) == 3:
        path = f"admin/{userId}"
    else:
        return jsonify({"status": "error"}), 400

    db.reference(path).update({"email": newEmail})

    del reset_tokens[userId]

    return jsonify({"status": "success",
                    "message": "เปลี่ยนอีเมลสำเร็จ",
                    "newEmail": newEmail}), 200

@app.route("/change-password", methods=["POST"])
def change_password():
    decoded = verify_token()
    if not decoded:
        return jsonify({"status": "unauthorized"}), 401
    
    userId = decoded["userId"]
    print(userId)
    
    
    if len(userId) == 9:
        path = f"students/{userId}"
    elif len(userId) == 5:
        path = f"teacher/{userId}"
    elif len(userId) == 3:
        path = f"admin/{userId}"
    
    user = db.reference(path).get()
    oldPassword = request.json.get("oldPassword")
    new_password = request.json.get("newPassword")
    
    if not user:
        return jsonify({"status": "user_not_found"}), 404
    
    if not verify_password(oldPassword, user["password"]):
        
        return jsonify({"status": "current_password_incorrect"}), 401
    
    new_hashed_password = hash_password(new_password)
    if verify_password(new_password, user["password"]):
        
        return jsonify({"status": "same_password"}), 405
    db.reference(path).update({
        "password": new_hashed_password,
    })
    
    return jsonify({"status": "success", "message": "Password changed successfully"})

@app.route("/reset-password", methods=["POST"])
def reset_password():
    data = request.json
    userId = data.get("userId")
    newPassword = data.get("newPassword")
    
    if len(userId) == 9:
        path = f"students/{userId}"
    elif len(userId) == 5:
        path = f"teacher/{userId}"
    elif len(userId) == 3:
        path = f"admin/{userId}"
    
    user = db.reference(path).get()
    
    if not user:
        return jsonify({"status": "user_not_found"}), 404
    
    if verify_password(newPassword, user["password"]):
        return jsonify({"status": "same_password"}), 401
    
    new_hashed_password = hash_password(newPassword)
    db.reference(path).update({
        "password": new_hashed_password,
    })
    
    return jsonify({"status": "success", "message": "Password changed successfully"})

if __name__ == "__main__":
  
  app.run(host="0.0.0.0", port=5222, threaded=True,use_reloader=False)