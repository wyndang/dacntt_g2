from fastapi import APIRouter, HTTPException
from app.models.schemas import UserProfile
from app.core.config import db
from datetime import datetime

router = APIRouter(prefix="/user", tags=["user"])

@router.get("/{user_id}", response_model=UserProfile)
async def get_user_profile(user_id: str):
    doc = db.collection("users").document(user_id).get()
    if not doc.exists:
        raise HTTPException(status_code=404, detail="User not found")
    return UserProfile(**doc.to_dict())

@router.post("/profile")
async def update_profile(profile: UserProfile):
    db.collection("users").document(profile.uid).set(profile.dict(), merge=True)
    return {"message": "Profile updated"}

@router.get("/{user_id}/streak")
async def get_streak(user_id: str):
    doc = db.collection("users").document(user_id).get()
    if not doc.exists:
        return {"streak": 0}
    return {"streak": doc.to_dict().get("streak", 0)}
