from datetime import datetime, timedelta

def calculate_sm2(quality: int, interval: int, repetition: int, ease_factor: float):
    """
    SM-2 Algorithm Implementation
    quality: 0-5 (0: Again, 3: Hard, 4: Good, 5: Easy)
    """
    if quality >= 3:
        if repetition == 0:
            interval = 1
        elif repetition == 1:
            interval = 6
        else:
            interval = round(interval * ease_factor)
        repetition += 1
    else:
        repetition = 0
        interval = 1

    ease_factor = ease_factor + (0.1 - (5 - quality) * (0.08 + (5 - quality) * 0.02))
    if ease_factor < 1.3:
        ease_factor = 1.3

    next_review = datetime.now() + timedelta(days=interval)
    
    return interval, repetition, ease_factor, next_review
