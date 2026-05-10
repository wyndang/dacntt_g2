from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import Optional, Dict
from app.core.config import db
from datetime import datetime, timedelta
from google.cloud.firestore_v1.base_query import FieldFilter
from app.services.ai_service import generate_daily_vocab, generate_flashcard_deck_ai
import random

router = APIRouter(prefix="/word", tags=["word"])

class ReviewRequest(BaseModel):
    user_id: str
    word_id: str
    quality: int
    word_data: Optional[Dict] = None 

def sm2_calculate(quality: int, interval: int, repetitions: int, easiness: float):
    if quality >= 3:
        if repetitions == 0:
            interval = 1
        elif repetitions == 1:
            interval = 6
        else:
            interval = round(interval * easiness)
        repetitions += 1
    else:
        repetitions = 0
        interval = 1

    easiness += 0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02)
    easiness = max(1.3, easiness)
    return interval, easiness, repetitions

@router.post("/review")
async def review_word(request: ReviewRequest):
    word_ref = db.collection("users").document(request.user_id).collection("words").document(request.word_id)
    word_doc = word_ref.get()
    
    if word_doc.exists:
        data = word_doc.to_dict()
    else:
        data = request.word_data or {}
        data.update({"easiness": 2.5, "interval": 0, "repetitions": 0})
        
    new_interval, new_ef, new_reps = sm2_calculate(
        quality=request.quality,
        interval=data.get("interval", 0),
        repetitions=data.get("repetitions", 0),
        easiness=data.get("easiness", 2.5)
    )
    
    if request.quality == 5:
        new_ef = max(2.5, new_ef)
    
    next_review = datetime.now() + timedelta(days=new_interval)
    
    data.update({
        "word": data.get("word", request.word_id),
        "interval": new_interval,
        "easiness": new_ef,
        "repetitions": new_reps,
        "next_review": next_review,
        "last_reviewed": datetime.now()
    })
    
    word_ref.set(data)
    return {"message": "Success", "next_review": next_review}

@router.get("/daily/{user_id}")
async def get_daily_review(user_id: str, cefr_level: Optional[str] = None):
    today_str = datetime.now().strftime("%Y-%m-%d")
    daily_ref = db.collection("users").document(user_id).collection("daily_reviews").document(today_str)
    doc = daily_ref.get()

    if doc.exists:
        return {"words": doc.to_dict().get("words", [])}

    user_doc = db.collection("users").document(user_id).get()
    user_data = user_doc.to_dict() if user_doc.exists else {}
    
    # Ép lấy cefr_level từ Query Parameter (App Flutter truyền lên) thay vì mặc định lấy từ DB.
    cefr = cefr_level if cefr_level else user_data.get("cefr_level", "A1")
    
    # Lấy cả "interests" và "hobbies" đề phòng sai lệch schema
    interests_list = user_data.get("interests", user_data.get("hobbies", []))
    interests_str = ", ".join(interests_list) if interests_list else "general topics"

    words = await generate_daily_vocab(cefr, interests_str)
    
    for w in words:
        w['id'] = w['word'].replace(" ", "_").lower()

    daily_ref.set({"words": words, "date": today_str})
    return {"words": words}


@router.get("/adaptive-review/{user_id}")
async def get_adaptive_review(user_id: str):
    words_dict = {}
    
    # Lấy từ vựng cần ôn tập
    sm2_docs = db.collection("users").document(user_id).collection("words").where(filter=FieldFilter("easiness", "<", 2.5)).stream()
    for doc in sm2_docs:
        w = doc.to_dict()
        w['id'] = doc.id
        # Đảm bảo luôn có trường translation để Flutter hiển thị
        w['translation'] = w.get('translation') or w.get('vietnamese') or w.get('meaning') or "N/A"
        words_dict[doc.id] = w
        
    mistake_docs = db.collection("users").document(user_id).collection("words").where(filter=FieldFilter("repetitions", "==", 0)).stream()
    for doc in mistake_docs:
        w = doc.to_dict()
        w['id'] = doc.id
        # Đảm bảo luôn có trường translation
        w['translation'] = w.get('translation') or w.get('vietnamese') or w.get('meaning') or "N/A"
        words_dict[doc.id] = w
        
    words_list = list(words_dict.values())
    random.shuffle(words_list)
    
    return {"words": words_list[:5]}
    
class GenerateDeckRequest(BaseModel):
    topic: str
    cefr_level: str

@router.post("/generate-deck")
async def generate_deck(request: GenerateDeckRequest):
    try:
        words = await generate_flashcard_deck_ai(request.topic, request.cefr_level)
        return {"deck": words}
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))