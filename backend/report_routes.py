
import os
import uuid
import base64
import json
from pathlib import Path
from datetime import datetime, timezone

import firebase_admin
from firebase_admin import auth, credentials, firestore
from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from fastapi.responses import FileResponse

router = APIRouter()
security = HTTPBearer()

# Firebase Admin initialization
if not firebase_admin._apps:
    firebase_base64 = os.getenv("FIREBASE_SERVICE_ACCOUNT_BASE64")

    if firebase_base64:
        service_account_info = json.loads(
            base64.b64decode(firebase_base64).decode("utf-8")
        )
        firebase_credential = credentials.Certificate(service_account_info)

    else:
        credential_path = os.getenv("GOOGLE_APPLICATION_CREDENTIALS")

        if not credential_path:
            local_app_data = os.getenv("LOCALAPPDATA", "")
            credential_path = os.path.join(
                local_app_data, "MediConnect", "firebase-admin.json"
            )

        if not os.path.isfile(credential_path):
            raise RuntimeError(
                "Firebase Admin credentials were not configured."
            )

        firebase_credential = credentials.Certificate(credential_path)

    firebase_admin.initialize_app(firebase_credential)

db = firestore.client()

# Local storage: suitable for local hackathon demonstration only.
UPLOAD_DIR = Path(__file__).resolve().parent / "uploads"
UPLOAD_DIR.mkdir(parents=True, exist_ok=True)

MAX_FILE_SIZE = 10 * 1024 * 1024


def get_current_user(
    credentials_data: HTTPAuthorizationCredentials = Depends(security)
):
    try:
        decoded = auth.verify_id_token(
            credentials_data.credentials,
            check_revoked=True
        )
        uid = decoded["uid"]

        profile = db.collection("users").document(uid).get()

        if not profile.exists:
            raise HTTPException(status_code=403, detail="User profile not found.")

        return {
            "uid": uid,
            "role": profile.to_dict().get("role")
        }

    except HTTPException:
        raise
    except Exception:
        raise HTTPException(
            status_code=401,
            detail="Invalid or expired Firebase login. Please login again."
        )


def has_active_access(doctor_uid: str, patient_uid: str) -> bool:
    access_id = f"{doctor_uid}_{patient_uid}"
    access = db.collection("doctor_patient_access").document(access_id).get()

    if not access.exists:
        return False

    data = access.to_dict() or {}

    return (
        data.get("doctorUid") == doctor_uid
        and data.get("patientUid") == patient_uid
        and data.get("status") == "active"
    )


def serialize_report(document):
    data = document.to_dict() or {}
    created = data.get("createdAt")

    return {
        "reportId": document.id,
        "patientUid": data.get("patientUid"),
        "fileName": data.get("fileName"),
        "fileSize": data.get("fileSize"),
        "createdAt": created.isoformat() if created else None,
        "shared": data.get("shared", False)
    }


@router.post("/reports/upload")
async def upload_medical_report(
    file: UploadFile = File(...),
    share_with_doctors: bool = Form(False),
    user: dict = Depends(get_current_user)
):
    if user["role"] != "patient":
        raise HTTPException(status_code=403, detail="Only patients can upload reports.")

    original_name = Path(file.filename or "medical-report.pdf").name

    if Path(original_name).suffix.lower() != ".pdf":
        raise HTTPException(status_code=400, detail="Only PDF reports are supported.")

    content = await file.read()

    if not content:
        raise HTTPException(status_code=400, detail="The selected PDF is empty.")

    if len(content) > MAX_FILE_SIZE:
        raise HTTPException(status_code=413, detail="PDF must be smaller than 10 MB.")

    shared_doctors = []

    if share_with_doctors:
        access_docs = (
            db.collection("doctor_patient_access")
            .where("patientUid", "==", user["uid"])
            .where("status", "==", "active")
            .stream()
        )

        for access_doc in access_docs:
            access_data = access_doc.to_dict() or {}
            doctor_uid = access_data.get("doctorUid")

            if (
                doctor_uid
                and access_doc.id == f"{doctor_uid}_{user['uid']}"
                and has_active_access(doctor_uid, user["uid"])
            ):
                shared_doctors.append(doctor_uid)

    report_id = str(uuid.uuid4())
    stored_name = f"{report_id}.pdf"
    stored_path = UPLOAD_DIR / stored_name

    try:
        with open(stored_path, "wb") as output:
            output.write(content)

        db.collection("medical_reports").document(report_id).set({
            "patientUid": user["uid"],
            "fileName": original_name,
            "storedName": stored_name,
            "fileSize": len(content),
            "shared": bool(share_with_doctors),
            "sharedDoctorUids": shared_doctors,
            "createdAt": firestore.SERVER_TIMESTAMP
        })

    except Exception:
        if stored_path.exists():
            stored_path.unlink()
        raise HTTPException(status_code=500, detail="Could not save the medical report.")

    return {
        "success": True,
        "reportId": report_id,
        "fileName": original_name,
        "shared": bool(share_with_doctors),
        "sharedDoctorCount": len(shared_doctors),
        "message": "Report saved securely."
    }


@router.get("/patient/reports")
def get_patient_reports(user: dict = Depends(get_current_user)):
    if user["role"] != "patient":
        raise HTTPException(status_code=403, detail="Patient account required.")

    documents = (
        db.collection("medical_reports")
        .where("patientUid", "==", user["uid"])
        .stream()
    )

    return {
        "reports": [serialize_report(doc) for doc in documents]
    }


@router.get("/doctor/reports")
def get_doctor_reports(user: dict = Depends(get_current_user)):
    if user["role"] != "doctor":
        raise HTTPException(status_code=403, detail="Doctor account required.")

    documents = (
        db.collection("medical_reports")
        .where("sharedDoctorUids", "array_contains", user["uid"])
        .stream()
    )

    visible_reports = []

    for document in documents:
        data = document.to_dict() or {}
        patient_uid = data.get("patientUid")

        if (
            data.get("shared") is True
            and patient_uid
            and has_active_access(user["uid"], patient_uid)
        ):
            visible_reports.append(serialize_report(document))

    visible_reports.sort(
        key=lambda item: item.get("createdAt") or "",
        reverse=True
    )

    return {"reports": visible_reports}


@router.get("/reports/{report_id}/file")
def download_medical_report(
    report_id: str,
    user: dict = Depends(get_current_user)
):
    document = db.collection("medical_reports").document(report_id).get()

    if not document.exists:
        raise HTTPException(status_code=404, detail="Report not found.")

    data = document.to_dict() or {}
    patient_uid = data.get("patientUid")

    if user["role"] == "patient":
        if patient_uid != user["uid"]:
            raise HTTPException(status_code=403, detail="You cannot access this report.")

    elif user["role"] == "doctor":
        shared_doctors = data.get("sharedDoctorUids", [])

        if (
            data.get("shared") is not True
            or user["uid"] not in shared_doctors
            or not has_active_access(user["uid"], patient_uid)
        ):
            raise HTTPException(status_code=403, detail="Patient has not shared this report.")

    else:
        raise HTTPException(status_code=403, detail="Access denied.")

    stored_name = data.get("storedName", "")
    if Path(stored_name).name != stored_name:
        raise HTTPException(status_code=400, detail="Invalid stored file reference.")

    file_path = UPLOAD_DIR / stored_name

    if not file_path.is_file():
        raise HTTPException(status_code=404, detail="Stored PDF is unavailable.")

    return FileResponse(
        path=str(file_path),
        media_type="application/pdf",
        filename=data.get("fileName", "medical-report.pdf"),
        headers={"Cache-Control": "no-store"}
    )
