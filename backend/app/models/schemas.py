from pydantic import BaseModel
from typing import List, Optional, Dict, Any
from datetime import datetime

class UserBase(BaseModel):
    uid: str
    email: str
    display_name: Optional[str] = None

class UserProfile(UserBase):
    cefr_level: Optional[str] = "A1"
    hobbies: List[str] = []
    streak: int = 0
    last_login: Optional[datetime] = None

class WordBase(BaseModel):
    id: str
    word: str
    meaning: str
    example: Optional[str] = None

class WordProgress(WordBase):
    ease_factor: float = 2.5
    interval: int = 0
    repetition: int = 0
    next_review: datetime
    last_reviewed: Optional[datetime] = None

class QuizRequest(BaseModel):
    user_id: str
    cefr_level: str
    hobbies: List[str]

class QuizResponse(BaseModel):
    questions: List[Dict[str, Any]]

class AssessmentRequest(BaseModel):
    user_id: str
    answers: List[Dict[str, Any]]

class SM2Update(BaseModel):
    user_id: str
    word_id: str
    quality: int # 0-5 (Again, Hard, Good, Easy mapped to quality)

class ChatRequest(BaseModel):
    user_id: str
    message: str
    
from pydantic import BaseModel
from typing import List

class ReadingRequest(BaseModel):
    uid: str
    cefr_level: str
    topic: str
    target_words: List[str]
