from fastapi import APIRouter, HTTPException
from app.models.schemas import QuizRequest, AssessmentRequest, ReadingRequest
from pydantic import BaseModel
from typing import List, Dict, Any, Optional
from app.services.ai_service import (
    generate_placement_test, evaluate_test_results, generate_daily_challenge, 
    generate_mixed_quiz, explain_quiz_mistake, generate_adaptive_practice, generate_reading_passage
)
from app.core.config import db
from datetime import datetime

router = APIRouter(prefix="/quiz", tags=["quiz"])

class GenerateQuizRequest(BaseModel):
    uid: str
    topic: str
    cefr_level: str

@router.post("/generate")
async def generate_quiz(request: GenerateQuizRequest):
    user_doc = db.collection("users").document(request.uid).get()
    interests = []
    if user_doc.exists:
        data = user_doc.to_dict()
        # Gom nhóm cả hobbies và interests để tránh sót dữ liệu
        interests = data.get("interests", data.get("hobbies", []))
        
    return await generate_mixed_quiz(request.topic, request.cefr_level, interests)

@router.get("/placement/{cefr_level}")
async def get_placement(cefr_level: str):
    return await generate_placement_test(cefr_level)

@router.post("/evaluate")
async def evaluate_test(request: AssessmentRequest):
    result = await evaluate_test_results(request.answers)
    db.collection("users").document(request.user_id).set(result, merge=True)
    db.collection("quiz_history").add({
        "user_id": request.user_id,
        "cefr_level": result["cefr_level"],
        "timestamp": datetime.now(),
        "quiz_details": request.answers 
    })
    return result

@router.get("/daily/{user_id}")
async def get_daily(user_id: str, cefr_level: Optional[str] = None):
    user_doc = db.collection("users").document(user_id).get()
    if not user_doc.exists:
        raise HTTPException(status_code=404, detail="User not found")
    
    user_data = user_doc.to_dict()
    words_docs = db.collection("users").document(user_id).collection("words")\
                   .where("next_review", "<=", datetime.now()).limit(5).stream()
    words = [doc.to_dict()["word"] for doc in words_docs]
    
    # Ưu tiên lấy level từ Query parameter gửi lên
    level = cefr_level if cefr_level else user_data.get("cefr_level", "A1")
    user_hobbies = user_data.get("hobbies", user_data.get("interests", []))

    return await generate_daily_challenge(user_hobbies, level, words)

class MistakeRequest(BaseModel):
    question: str
    type: str
    user_answer: str
    correct_answer: str

@router.post("/explain")
async def explain_mistake(request: MistakeRequest):
    try:
        explanation = await explain_quiz_mistake(request.dict())
        return {"explanation": explanation}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

class PracticeRequest(BaseModel):
    cefr_level: str
    interests: List[str]
    target_words: List[str]

@router.post("/practice/adaptive")
async def create_adaptive_practice(req: PracticeRequest):
    try:
        questions = await generate_adaptive_practice(req.cefr_level, req.interests, req.target_words)
        return {"questions": questions}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))

@router.post("/generate-reading")
async def api_generate_reading(req: ReadingRequest):
    try:
        data = await generate_reading_passage(
            cefr_level=req.cefr_level,
            topic=req.topic,
            target_words=req.target_words
        )
        return data
    except Exception as e:
        print(f"LỖI TẠI ENDPOINT /generate-reading: {e}")
        raise HTTPException(status_code=500, detail=str(e))