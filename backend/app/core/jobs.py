from apscheduler.schedulers.background import BackgroundScheduler
from app.core.config import db
from datetime import datetime, timedelta

def reset_daily_quests():
    print(f"[{datetime.now()}] Resetting daily quests...")
    users = db.collection("users").stream()
    for user in users:
        # Reset daily quest status in Firestore
        db.collection("users").document(user.id).update({
            "daily_quest_completed": False,
            "daily_points": 0
        })

def update_streaks():
    print(f"[{datetime.now()}] Updating streaks...")
    users = db.collection("users").stream()
    yesterday = (datetime.now() - timedelta(days=1)).date()
    
    for user in users:
        data = user.to_dict()
        last_login = data.get("last_login")
        if last_login:
            # If they haven't logged in since before yesterday, reset streak
            if last_login.date() < yesterday:
                db.collection("users").document(user.id).update({"streak": 0})
        else:
            db.collection("users").document(user.id).update({"streak": 0})

def query_due_reviews():
    print(f"[{datetime.now()}] Querying due reviews for all users...")
    now = datetime.now()
    users = db.collection("users").stream()
    for user in users:
        due_words = db.collection("users").document(user.id).collection("words")\
                      .where("next_review", "<=", now).stream()
        count = len(list(due_words))
        if count > 0:
            print(f"User {user.id} has {count} words due for review.")
            # Here you could send a push notification

def start_scheduler():
    scheduler = BackgroundScheduler()
    # Run at 00:00 every day
    scheduler.add_job(reset_daily_quests, 'cron', hour=0, minute=0)
    scheduler.add_job(update_streaks, 'cron', hour=0, minute=0)
    scheduler.add_job(query_due_reviews, 'cron', hour=0, minute=0)
    scheduler.start()
