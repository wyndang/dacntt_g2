from fastapi import FastAPI, Query
from app.routers import user, quiz, word, chatbot
from app.core.jobs import start_scheduler
from app import email_service 
from fastapi.middleware.cors import CORSMiddleware
from app.reading_data import reading_library_data
from fastapi import File, UploadFile
import whisper

app = FastAPI(title="Adaptive Learning API")
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # Cho phép tất cả các đường dẫn web truy cập
    allow_credentials=True,
    allow_methods=["*"],  # Cho phép mọi phương thức (GET, POST, PUT, DELETE...)
    allow_headers=["*"],  # Cho phép mọi loại Header
)
# Register routers
app.include_router(user.router)
app.include_router(quiz.router)
app.include_router(word.router)
app.include_router(chatbot.router)
app.include_router(email_service.router)
@app.on_event("startup")
async def startup_event():
    start_scheduler()

@app.get("/")
async def root():
    return {"message": "Welcome to Adaptive Learning API"}

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)

# Tải model AI Whisper nhẹ nhất (chỉ tốn khoảng 150MB RAM, siêu nhanh)
whisper_model = whisper.load_model("tiny.en")

@app.post("/api/speech-to-text")
async def convert_speech_to_text(audio_file: UploadFile = File(...)):
    try:
        # Lưu file audio tạm
        file_location = f"temp_{audio_file.filename}"
        with open(file_location, "wb") as f:
            f.write(await audio_file.read())
            
        # AI dịch giọng nói thành chữ
        result = whisper_model.transcribe(file_location)
        
        return {"text": result["text"]}
    except Exception as e:
        return {"error": str(e)}
        
@app.get("/api/reading-library")
async def get_reading_library(page: int = Query(1, description="Trang hiện tại"), 
                              limit: int = Query(10, description="Số chủ đề mỗi trang")):
    
    # 1. Tính toán vị trí cắt mảng (Pagination Logic)
    start_index = (page - 1) * limit
    end_index = start_index + limit
    
    # 2. Cắt đúng số lượng dữ liệu
    paginated_data = reading_library_data[start_index:end_index]
    
    # 3. Trả về cho Flutter
    return {
        "status": "success", 
        "page": page,
        "limit": limit,
        "total_topics": len(reading_library_data),
        "data": paginated_data
    }