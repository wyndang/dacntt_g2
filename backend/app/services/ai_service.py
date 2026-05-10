import json
from app.core.config import model, db
import google.generativeai as genai
import re

async def generate_placement_test(cefr_level: str):
    prompt = f"""
    Generate a 10-question English placement test for level {cefr_level}.
    Include questions about Grammar, Vocabulary, and Reading.
    Return ONLY a JSON object in this format:
    {{
        "questions": [
            {{
                "id": "1",
                "question": "question text",
                "options": ["A", "B", "C", "D"],
                "answer": "correct option",
                "type": "Grammar"
            }}
        ]
    }}
    """
    response = model.generate_content(prompt)
    return json.loads(response.text.replace('```json', '').replace('```', '').strip())

async def evaluate_test_results(answers: list):
    prompt = f"""
    Evaluate these test answers and determine the user's CEFR level (A1, A2, B1, B2, C1, C2).
    Identify strengths and weaknesses (Idioms, Phrasal Verbs, Grammar).
    Answers: {json.dumps(answers)}
    Return ONLY a JSON object:
    {{
        "cefr_level": "B1",
        "strengths": ["Grammar"],
        "weaknesses": ["Idioms"],
        "recommendation": "Focus on daily conversation"
    }}
    """
    response = model.generate_content(prompt)
    return json.loads(response.text.replace('```json', '').replace('```', '').strip())

async def generate_daily_challenge(hobbies: list, cefr_level: str, words: list):
    prompt = f"""
    Create a daily English challenge for a user with hobbies: {hobbies} and level {cefr_level}.
    Incorporate these words the user is learning: {words}.
    Create a short story with 5 fill-in-the-blank questions.
    Return ONLY a JSON object:
    {{
        "story": "story text with [1], [2]...",
        "questions": [
            {{ "id": 1, "options": ["word1", "word2"], "answer": "word1" }}
        ]
    }}
    """
    response = model.generate_content(prompt)
    return json.loads(response.text.replace('```json', '').replace('```', '').strip())

async def get_bot_response(message: str, user_id: str):
    # 1. Fetch user's learning history from Firebase
    learned_words = []
    if user_id and user_id != "anonymous_user":
        docs = db.collection("users").document(user_id).collection("words").limit(50).stream()
        learned_words = [doc.to_dict().get("word", "").lower() for doc in docs]

    words_context = ", ".join(learned_words) if learned_words else "No data"

    # 2. Strict Prompting with Branching Logic
    prompt = f"""
    You are a smart English Tutor.
    STRICT FORMATTING RULES (NO COMPROMISE):
    1. TUYỆT ĐỐI KHÔNG dùng dấu sao (*) hay thăng (#) để định dạng. Chỉ dùng văn bản thuần và dấu gạch ngang (-) để liệt kê.
    2. CÁC TIÊU ĐỀ (như Definition, Examples, How to use) PHẢI VIẾT IN HOA TOÀN BỘ hoặc KẾT THÚC BẰNG DẤU HAI CHẤM (:).
    3. ĐỐI VỚI LÝ THUYẾT / ĐỊNH NGHĨA: Viết bằng Tiếng Anh trước, sau đó BẮT BUỘC cung cấp bản dịch Tiếng Việt nằm gọn trong ngoặc đơn ở ngay phía sau.
       -> Ví dụ: Prefer expresses a stronger liking for one thing over another. (Prefer diễn tả sự yêu thích mạnh mẽ hơn cho một thứ so với thứ khác.)
    4. ĐỐI VỚI CÂU VÍ DỤ: Viết câu Tiếng Anh trước, sau đó BẮT BUỘC cung cấp bản dịch Tiếng Việt nằm gọn trong ngoặc đơn.
       -> Ví dụ: I prefer coffee to tea. (Tôi thích cà phê hơn trà.)
    5. Giải thích đúng trọng tâm, dễ hiểu, không lan man như từ điển..

    USER'S LEARNING CONTEXT:
    The user has previously learned the following words in the app: [{words_context}].

    RESPONSE BRANCHING BASED ON USER'S INPUT: "{message}"

    CASE A - IF THE USER ASKS ABOUT A SPECIFIC VOCABULARY WORD:
    - Praise them if the word is in their [USER'S LEARNING CONTEXT], or welcome the new word if it is not.
    - Provide: Brief meaning -> IPA pronunciation -> 1 specific Example sentence -> Vietnamese translation of the example sentence directly below it.

    CASE B - IF THE USER ASKS ABOUT GRAMMAR:
    - Briefly explain when/how to use it.
    - Provide 2 specific Example sentences with their Vietnamese translations directly below.

    CASE C - IF THE USER ASKS TO TRANSLATE A VIETNAMESE SENTENCE TO ENGLISH:
    - Provide IPA pronunciation for each key vocabulary word in the English sentence.
    - Translate like a Native Speaker.
    - Translate in a Formal tone.
    - Translate in an Informal tone.

    CASE D - IF THE USER ASKS TO TRANSLATE AN ENGLISH SENTENCE TO VIETNAMESE:
    - Provide a Natural (smooth) translation.
    - Provide a Literal (word-for-word) translation.

    Format your response right now according to the rules above.
    """

    response = model.generate_content(prompt)
    # Manually clean any accidental markdown artifacts
    clean_text = response.text.replace('*', '').replace('|', '').strip()
    return clean_text
async def generate_mixed_quiz(topic: str, cefr_level: str, interests: list = None):
    # Xử lý chuỗi sở thích để đưa vào Prompt
    interest_str = ", ".join(interests) if interests else "general topics"
    
    prompt = f"""
    You are an expert English test creator. Generate a 10-question mixed English quiz for a student at CEFR level {cefr_level} about the topic: "{topic}".
    CRITICAL RULE: The context and sentences in the questions MUST be inspired by the user's interests: {interest_str}.
    
    Return ONLY a valid JSON array. Do not use markdown formatting like ```json.
    
    STRICT RULES FOR QUESTIONS:
    1. For 'fill_blank' questions, you MUST provide a long context sentence explaining the situation. Do NOT write vague sentences like 'My mom is a good ___'. Instead, write: 'My mom is a good ___. She always cooks delicious meals and takes care of us patiently. (Hint: starts with m)'.
    2. Always include a (Hint: starts with [letter]) at the end of fill_blank questions.

    The array must contain exactly 10 questions. Randomly mix these 3 types:
    1. "multiple_choice": Requires "question", an array of 4 "options", and the correct "answer".
    2. "fill_blank": Requires "question" (with a blank "___" and hint) and the "answer".
    3. "listening": Requires "question" (instruction), "audio_text" (the word/phrase to be spoken), and the "answer" (what user must type).
    """
    
    response = model.generate_content(prompt)
    clean_text = response.text.replace('```json', '').replace('```', '').strip()
    import json
    return json.loads(clean_text)
    
    

async def generate_daily_vocab(cefr_level: str, interests: str = ""):
    prompt = f"""
    You are an English teacher. Generate exactly 5 random English vocabulary words suitable for a student at CEFR level {cefr_level}.
    Return ONLY a valid JSON array. Do not use markdown blocks like ```json.
    CRITICAL RULE: The vocabulary MUST be heavily related to these user interests: {interests}.
    Each object in the array MUST have exactly these keys:
    - "word": the English word
    - "pronunciation": IPA pronunciation
    - "meaning": Vietnamese translation
    - "ai_example": A short English example sentence.
    """
    response = model.generate_content(prompt)
    clean_text = response.text.replace('```json', '').replace('```', '').strip()
    return json.loads(clean_text)


async def explain_quiz_mistake(data: dict):
    q_type = data.get("type", "unknown")
    question = data.get("question", "")
    user_ans = data.get("user_answer", "")
    correct_ans = data.get("correct_answer", "")

    prompt = f"""
    Bạn là một Gia sư Tiếng Anh thông minh. Học sinh vừa làm sai một câu hỏi Quiz.
    Loại câu hỏi: {q_type}
    Câu hỏi: "{question}"
    Học sinh chọn: "{user_ans}"
    Đáp án đúng: "{correct_ans}"

    NHIỆM VỤ: Giải thích lỗi sai cho học sinh bằng Tiếng Việt.
	QUY TẮC TRÌNH BÀY BẮT BUỘC (KHÔNG THỎA HIỆP):
    1. TUYỆT ĐỐI KHÔNG dùng dấu sao (*) hay thăng (#) để định dạng. Chỉ dùng văn bản thuần và dấu gạch ngang (-) để liệt kê.
    2. CÁC TIÊU ĐỀ (như Definition, Examples, How to use) PHẢI VIẾT IN HOA TOÀN BỘ hoặc KẾT THÚC BẰNG DẤU HAI CHẤM (:).
    3. ĐỐI VỚI LÝ THUYẾT / ĐỊNH NGHĨA: Viết bằng Tiếng Anh trước, sau đó BẮT BUỘC cung cấp bản dịch Tiếng Việt nằm gọn trong ngoặc đơn ở ngay phía sau.
       -> Ví dụ: Prefer expresses a stronger liking for one thing over another. (Prefer diễn tả sự yêu thích mạnh mẽ hơn cho một thứ so với thứ khác.)
    4. ĐỐI VỚI CÂU VÍ DỤ: Viết câu Tiếng Anh trước, sau đó BẮT BUỘC cung cấp bản dịch Tiếng Việt nằm gọn trong ngoặc đơn.
       -> Ví dụ: I prefer coffee to tea. (Tôi thích cà phê hơn trà.)
    5. Giải thích đúng trọng tâm, dễ hiểu, không lan man như từ điển.

    HƯỚNG DẪN TRÌNH BÀY THEO TỪNG LOẠI LỖI:
    - Nếu là câu hỏi NGHE (listening):
      + Viết phiên âm IPA của đáp án đúng ở ngay dòng đầu tiên, bọc trong dấu / /.
      + Chỉ ra học sinh đã nghe nhầm hoặc viết sai chính tả chỗ nào.
      + Giải thích nghĩa Tiếng Việt của từ đó.
      
    - Nếu là câu hỏi NGỮ PHÁP (điền từ loại, chia thì):
      + Nêu rõ tên chủ điểm lý thuyết ngữ pháp.
      + Cung cấp Cấu trúc/Công thức cụ thể.
      + Chỉ ra tại sao câu hỏi này lại áp dụng công thức đó.
      
    - Nếu là câu hỏi TỪ VỰNG (multiple_choice, fill_blank):
      + Viết phiên âm IPA của đáp án đúng ở ngay dòng đầu tiên, bọc trong dấu / /.
      + Giải thích nghĩa Tiếng Việt của từ.
      + Phân tích các trường hợp sử dụng (các nghĩa khác nhau) của từ này trong thực tế.
      + ĐẶC BIỆT: Phân tích TẠI SAO từ này lại phù hợp với ngữ cảnh của câu hỏi "{question}".

    Hãy bắt đầu viết lời giải thích ngay bây giờ:
    """
    
    response = model.generate_content(prompt)
    clean_text = response.text.replace('*', '').replace('|', '').replace('#', '').strip()
    return clean_text

import json
import re

async def generate_flashcard_deck_ai(topic: str, cefr_level: str):
    prompt = f"""
    You are an expert English teacher. A student wants to learn about: "{topic}".
    Generate a flashcard deck of exactly 10 useful English words/phrases for CEFR level {cefr_level}.
    
    CRITICAL INSTRUCTION: Return ONLY a valid JSON object. Do not include markdown (no ```json).
    The JSON object MUST strictly follow this structure:
    {{
        "broad_category": "A general 1-2 word category in English (e.g., if user inputs 'du lịch' or 'Space Travel', this should be 'Travel'. If 'bóng đá', this is 'Sports').",
        "deck_name": "A cool, short English name for this specific deck based on user input (e.g., 'Space Travel').",
        "words": [
            {{
                "word": "English word",
                "pronunciation": "IPA pronunciation",
                "translation": "Vietnamese translation",
                "ai_example": "A short English sentence (no double quotes inside)"
            }}
        ]
    }}
    """
    
    response = model.generate_content(prompt)
    raw_text = response.text
    
    # Dùng Regex để bắt trọn khối JSON Object {...}
    match = re.search(r'\{.*\}', raw_text, re.DOTALL)
    
    if match:
        clean_text = match.group(0)
    else:
        clean_text = raw_text.replace('```json', '').replace('```', '').strip()
        
    try:
        return json.loads(clean_text)
    except json.JSONDecodeError as e:
        print(f"🔥 LỖI PARSE JSON TỪ AI: {e}\nRaw Text: {raw_text}")
        raise Exception("AI generated invalid format.")

async def generate_adaptive_practice(cefr_level: str, interests: list, target_words: list):
    interest_str = ", ".join(interests) if interests else "general topics"
    words_str = ", ".join(target_words)

    prompt = f"""
    You are an expert English test creator. Generate a 10-question mixed English practice quiz for a student at CEFR level {cefr_level}.

    CRITICAL RULES (NO COMPROMISE):
    1. You MUST test the user on these exact vocabulary words: [{words_str}]. The answer to every question MUST be one of these words.
    2. The context of the sentences MUST be inspired by the user's interests: {interest_str}.
    3. Return ONLY a valid JSON array. Do not use markdown formatting like ```json.

    The array must contain exactly 10 questions mixing 'multiple_choice' and 'fill_blank'.
    - "multiple_choice": Requires "question", an array of 4 "options", and the correct "answer".
    - "fill_blank": Requires "question" (with a blank "___" and a hint: 'starts with [letter]...') and the "answer".
    """

    try:
        response = model.generate_content(prompt)
        clean_text = response.text.replace('```json', '').replace('```', '').strip()
        import json
        return json.loads(clean_text)
    except Exception as e:
        print(f"Lỗi AI Practice: {e}")
        # Dữ liệu dự phòng khi mất kết nối hoặc hết hạn mức API
        return [{"type": "multiple_choice", "question": f"Choose the correct word: {target_words[0]}", "options": target_words[:4], "answer": target_words[0]}]

# =====================================================================
# HÀM MỚI: SINH BÀI ĐỌC HIỂU (ADAPTIVE READING) - ĐÃ FIX LỖI TIẾNG VIỆT
# =====================================================================
async def generate_reading_passage(cefr_level: str, topic: str, target_words: list) -> dict:
    words_str = ", ".join(target_words)
    prompt = f"""
    You are an expert IELTS Examiner and Storyteller. The user is currently at {cefr_level} level.
    They need to practice reading about this topic: "{topic}".
    You MUST naturally include all of these specific vocabulary words into the text: {words_str}.

    CRITICAL LANGUAGE RULE: 
    EVERYTHING MUST BE STRICTLY 100% IN ENGLISH. DO NOT USE VIETNAMESE OR ANY OTHER LANGUAGE IN THE PASSAGE, QUESTIONS, OPTIONS, OR EXPLANATIONS.

    Task 1: Write an academic or narrative passage (approx 200-250 words) about the topic. The complexity of grammar and vocabulary must strictly match IELTS standards for a {cefr_level} student.

    Task 2: Create exactly 4 IELTS-style reading comprehension questions based on the passage:
    - Question 1: Identifying the Main Idea (Multiple Choice A, B, C, D)
    - Question 2: Detail extraction (Multiple Choice A, B, C, D)
    - Question 3: Inference / Implication (Multiple Choice A, B, C, D)
    - Question 4: True / False / Not Given (Options must be exactly "True", "False", "Not Given")

    Return ONLY a valid JSON object matching this exact schema. Do NOT wrap it in markdown tags like ```json:
    {{
      "title": "Passage Title",
      "content": "The generated reading passage... (use \\n\\n for paragraphs)",
      "highlighted_words": {json.dumps(target_words)},
      "questions": [
        {{
          "type": "main_idea",
          "question": "What is the main purpose of the passage?",
          "options": ["A", "B", "C", "D"],
          "correct_answer": "A",
          "explanation": "Short explanation why A is correct."
        }}
      ]
    }}
    """
    
    response = model.generate_content(prompt)
    text = response.text
    
    # Làm sạch dữ liệu JSON trả về
    match = re.search(r'\{.*\}', text, re.DOTALL)
    if match:
        clean_json = match.group(0)
    else:
        clean_json = text.replace('```json', '').replace('```', '').strip()

    try:
        return json.loads(clean_json)
    except json.JSONDecodeError as e:
        print("Lỗi JSON Decode Reading:", e)
        print("Raw text:", text)
        raise Exception("AI returned invalid data format for Reading.")