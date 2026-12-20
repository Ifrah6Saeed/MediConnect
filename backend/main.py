import os
import time

from dotenv import load_dotenv
from fastapi import FastAPI, UploadFile, File, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from google import genai
from google.genai import types

load_dotenv()

# Railway par khali folders git mein nahi aate, isliye yahan bana lete hain
os.makedirs("uploads", exist_ok=True)

app = FastAPI(
    title="MediConnect API",
    description="AI-Powered Smart Healthcare Assistant",
    version="1.0.0"
)

# Hackathon demo ke liye sab origins allowed (Flutter web / localhost / deployed)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/")
def home():
    return {
        "message": "Welcome to MediConnect API",
        "status": "Running"
    }


@app.get("/health")
def health_check():
    return {
        "status": "healthy",
        "application": "MediConnect",
        "version": "1.0.0"
    }


@app.post("/analyze-report")
def analyze_report(file: UploadFile = File(...)):

    api_key = os.getenv("GEMINI_API_KEY")

    if not api_key:
        raise HTTPException(
            status_code=500,
            detail="Gemini API key is missing. Set GEMINI_API_KEY in environment variables."
        )

    allowed_types = {
        ".pdf": "application/pdf",
        ".png": "image/png",
        ".jpg": "image/jpeg",
        ".jpeg": "image/jpeg"
    }

    extension = os.path.splitext(file.filename or "")[1].lower()

    if extension not in allowed_types:
        raise HTTPException(
            status_code=400,
            detail="Only PDF, JPG and PNG files are supported."
        )

    try:
        file_bytes = file.file.read()

        if not file_bytes:
            raise HTTPException(
                status_code=400,
                detail="The uploaded file is empty."
            )

        if len(file_bytes) > 10 * 1024 * 1024:
            raise HTTPException(
                status_code=413,
                detail="File size must be less than 10 MB."
            )

        prompt = """
        You are MediConnect, a medical report explanation assistant.

        Analyze the uploaded medical report and explain it in simple,
        patient-friendly English.

        Organize your response into these sections:

        1. REPORT SUMMARY
        Briefly explain what the report contains.

        2. TEST RESULTS
        List available test names, values, units and reference ranges.

        3. ABNORMAL VALUES
        Identify values marked high or low according to the report's
        own reference ranges. If ranges are missing, say so.

        4. SIMPLE EXPLANATION
        Explain medical terms in easy language.

        5. QUESTIONS TO ASK YOUR DOCTOR
        Suggest useful questions the patient can discuss with a doctor.

        IMPORTANT:
        - Do not diagnose any disease.
        - Do not prescribe medicines or treatments.
        - Do not invent missing test values or reference ranges.
        - Mention unclear or unreadable information.
        - Encourage discussion with a qualified doctor.
        """

        client = genai.Client(api_key=api_key)

        try:
            response = None
            last_error = None

            # Model names wahi hain jo tumhare local code mein chal rahe the.
            # Agar 503 aaye toh Google AI Studio se exact naam check karo.
            models_to_try = [
                "gemini-3.8-flash",
                "gemini-3.5-flash-lite"
            ]

            for model_name in models_to_try:
                for attempt in range(2):
                    try:
                        print(f"Trying {model_name}, attempt {attempt + 1}")

                        response = client.models.generate_content(
                            model=model_name,
                            contents=[
                                prompt,
                                types.Part.from_bytes(
                                    data=file_bytes,
                                    mime_type=allowed_types[extension]
                                )
                            ]
                        )

                        if response.text:
                            print(f"Success with {model_name}")
                            break

                    except Exception as e:
                        last_error = e
                        response = None
                        print(f"{model_name} failed: {e}")

                        if attempt == 0:
                            time.sleep(2)

                if response is not None and response.text:
                    break

            if response is None or not response.text:
                raise HTTPException(
                    status_code=503,
                    detail=f"AI service unavailable. {last_error}"
                )

            return {
                "success": True,
                "file_name": file.filename,
                "analysis": response.text
            }

        finally:
            client.close()

    except HTTPException:
        raise

    except Exception as e:
        print(f"Report analysis error: {e}")

        raise HTTPException(
            status_code=502,
            detail=f"Report analysis failed: {str(e)}"
        )

    finally:
        file.file.close()


# Router import neeche hi rakha hai (jaisa pehle tha), taake app pehle ban jaye
from report_routes import router as report_router  # noqa: E402

app.include_router(report_router)