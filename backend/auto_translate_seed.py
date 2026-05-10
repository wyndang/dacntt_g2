import csv
import time
import random
import eng_to_ipa as ipa
import firebase_admin
from firebase_admin import credentials, firestore
from deep_translator import GoogleTranslator

# Khởi tạo Firebase
cred = credentials.Certificate("serviceAccountKey.json")
try:
    firebase_admin.initialize_app(cred)
except ValueError:
    pass

db = firestore.client()
translator = GoogleTranslator(source='en', target='vi')

WORDS_PER_MODULE = 20  # Mỗi bài 20 từ vựng

def get_phonetic_and_translation(word):
    """Hàm lấy Phiên âm và Dịch nghĩa an toàn"""
    # 1. Lấy phiên âm
    phonetic_text = ipa.convert(word)
    # eng_to_ipa trả về word* nếu không tìm thấy, ta xóa dấu * đi
    phonetic_text = phonetic_text.replace('*', '')
    phonetic = f"/{phonetic_text}/" if phonetic_text else ""

    # 2. Dịch nghĩa tiếng Việt
    try:
        vi_meaning = translator.translate(word)
        vi = vi_meaning.lower() if vi_meaning else ""
    except Exception as e:
        print(f" Lỗi dịch từ '{word}': {e}")
        time.sleep(2)
        vi = ""
        
    return phonetic, vi

def process_and_seed(csv_file_path):
    # Dictionary chứa các từ đã phân loại theo Level
    level_words_map = {
        'A1': [], 'A2': [], 'B1': [], 'B2': [], 'C1': [], 'C2': []
    }
    
    print(f"Đang đọc dữ liệu gốc từ: {csv_file_path}...")
    
    try:
        with open(csv_file_path, mode='r', encoding='utf-8-sig') as file:
            csv_reader = csv.DictReader(file)
            for row in csv_reader:
                # Lấy dữ liệu từ 2 cột: headword và CEFR
                raw_word = row.get('headword', '').strip().lower()
                level = row.get('CEFR', '').strip().upper()
                
                # Xử lý các từ có dấu gạch chéo (VD: a.m./am -> lấy chữ đầu)
                word = raw_word.split('/')[0].strip()
                
                if word and level in level_words_map:
                    level_words_map[level].append(word)
    except Exception as e:
        print(f"Lỗi đọc file: {e}")
        return

    print("-> Đã phân loại xong. Bắt đầu DỊCH, LẤY PHIÊN ÂM và ĐẨY lên Firebase...\n")

    for level, words_list in level_words_map.items():
        # Xóa trùng lặp và xáo trộn ngẫu nhiên (chống học theo bảng chữ cái)
        words_list = list(dict.fromkeys(words_list))
        random.shuffle(words_list)
        
        total_words = len(words_list)
        if total_words == 0:
            continue
            
        print(f"\n================ CẤP ĐỘ {level} ({total_words} từ) ================")
        
        # Chia nhỏ thành các bài học (20 từ/bài)
        modules_data = [words_list[i:i + WORDS_PER_MODULE] for i in range(0, total_words, WORDS_PER_MODULE)]
        
        for index, en_words in enumerate(modules_data):
            module_id = index + 1
            print(f" Đang xử lý Bài {module_id}...", end="", flush=True)
            
            flashcards = []
            for en_w in en_words:
                pho, vi = get_phonetic_and_translation(en_w)
                flashcards.append({
                    "en": en_w,
                    "phonetic": pho,
                    "vi": vi,
                    "example": "" # Tạm để trống ví dụ để chạy cho nhanh
                })
            
            # Đẩy lên Firestore
            doc_ref = db.collection("syllabus").document(level).collection("modules").document(str(module_id))
            doc_ref.set({
                "module_id": module_id,
                "title": f"Vocabulary Set {module_id}",
                "grammar_focus": f"Từ vựng {level} chuẩn CEFR",
                "words": flashcards, 
            })
            print(f" -> Đã đẩy lên mạng!")
            
            # Nghỉ 1 chút để không bị Google Translate chặn IP
            time.sleep(1)

    print("\n--- HOÀN TẤT TOÀN BỘ QUÁ TRÌNH ---")

if __name__ == "__main__":
    # Đổi tên tệp thành tên file CSV của bạn
    process_and_seed("dataset.csv")