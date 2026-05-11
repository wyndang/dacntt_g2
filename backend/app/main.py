from fastapi import FastAPI, Query, File, UploadFile
from app.routers import user, quiz, word, chatbot
from app.core.jobs import start_scheduler
from app import email_service
from fastapi.middleware.cors import CORSMiddleware
from app.reading_data import reading_library_data
from contextlib import asynccontextmanager
from groq import Groq
import os, subprocess, asyncio
from dotenv import load_dotenv # Thêm dòng này
load_dotenv()

# Bây giờ os.getenv sẽ tự động lấy được mã Groq từ file .env
api_key = os.getenv("GROQ_API_KEY", "")
groq_client = Groq(api_key=api_key)

@asynccontextmanager
async def lifespan(app: FastAPI):
    start_scheduler()
    yield

app = FastAPI(title="Adaptive Learning API", lifespan=lifespan)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(user.router)
app.include_router(quiz.router)
app.include_router(word.router)
app.include_router(chatbot.router)
app.include_router(email_service.router)

@app.get("/")
async def root():
    return {"message": "Welcome to Adaptive Learning API"}

# ════════════════════════════════════════════════════════
# SPEECH TO TEXT — dùng Groq Whisper API (nhanh ~1-2 giây)
# ════════════════════════════════════════════════════════
@app.post("/api/speech-to-text")
async def convert_speech_to_text(audio_file: UploadFile = File(...)):
    raw_path = None
    wav_path = None
    try:
        content = await audio_file.read()
        print(f"[STT] Nhận: {audio_file.filename} | {len(content)} bytes")

        if not content:
            return {"text": "", "error": "File rỗng"}

        # Lưu file gốc
        ext = os.path.splitext(audio_file.filename or "audio.webm")[1] or ".webm"
        raw_path = f"/tmp/audio_raw{ext}"
        with open(raw_path, "wb") as f:
            f.write(content)

        # Convert sang mp3 — Groq nhận tốt nhất với mp3, nhẹ hơn wav
        wav_path = "/tmp/audio_converted.mp3"
        proc = subprocess.run([
            "ffmpeg", "-y", "-i", raw_path,
            "-ar", "16000", "-ac", "1",
            "-b:a", "64k",   # bitrate thấp — đủ chất lượng, upload nhanh
            wav_path
        ], capture_output=True, timeout=10)

        if proc.returncode != 0:
            print(f"[ffmpeg ERR] {proc.stderr.decode()}")
            wav_path = raw_path  # fallback dùng file gốc

        target = wav_path if os.path.exists(wav_path) else raw_path

        # Gọi Groq API — chạy trên thread riêng tránh block event loop
        def call_groq():
            with open(target, "rb") as f:
                transcription = groq_client.audio.transcriptions.create(
                    file=(os.path.basename(target), f),
                    model="whisper-large-v3-turbo",  # nhanh nhất, chính xác nhất
                    language="en",
                    response_format="text",
                )
            return transcription

        text = await asyncio.wait_for(
            asyncio.to_thread(call_groq),
            timeout=15.0  # timeout 15 giây — thực tế thường 1-3 giây
        )

        text = (text or "").strip()
        print(f"[STT] Kết quả: '{text}'")
        return {"text": text}

    except asyncio.TimeoutError:
        print("[STT] TIMEOUT")
        return {"text": "", "error": "Timeout, thử lại"}
    except Exception as e:
        print(f"[STT ERROR] {e}")
        return {"text": "", "error": str(e)}
    finally:
        for p in [raw_path, wav_path]:
            if p and p != raw_path and os.path.exists(p):
                try: os.remove(p)
                except: pass
        if raw_path and os.path.exists(raw_path):
            try: os.remove(raw_path)
            except: pass

@app.get("/api/reading-library")
async def get_reading_library(
    page: int = Query(1), limit: int = Query(10)
):
    start = (page - 1) * limit
    return {
        "status": "success", "page": page, "limit": limit,
        "total_topics": len(reading_library_data),
        "data": reading_library_data[start:start+limit]
    }

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)