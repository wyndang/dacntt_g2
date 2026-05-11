import firebase_admin
from firebase_admin import credentials, firestore
import json
import datetime # Thêm thư viện xử lý thời gian

# Khởi tạo kết nối
cred = credentials.Certificate("serviceAccountKey.json")
if not firebase_admin._apps:
    firebase_admin.initialize_app(cred)

db = firestore.client()

# --- ĐOẠN CODE MỚI: Xử lý các kiểu dữ liệu đặc biệt của Firebase ---
class FirestoreEncoder(json.JSONEncoder):
    def default(self, obj):
        # Nếu gặp dữ liệu là Thời gian, chuyển nó thành chuỗi (ví dụ: "2026-05-10T15:30:00")
        if isinstance(obj, datetime.datetime):
            return obj.isoformat()
        # Nếu gặp DocumentReference (đường dẫn liên kết), chuyển thành chuỗi
        if hasattr(obj, 'path'):
            return obj.path
        return super().default(obj)
# ------------------------------------------------------------------

def export_all_to_single_file(filename="firestore_all_data.json"):
    print("Đang quét toàn bộ cơ sở dữ liệu Firestore...")
    
    collections = db.collections()
    all_data = {}
    
    for collection in collections:
        collection_name = collection.id
        print(f" -> Đang tải dữ liệu từ collection: '{collection_name}'...")
        
        docs = collection.stream()
        collection_data = {}
        
        for doc in docs:
            collection_data[doc.id] = doc.to_dict()
            
        all_data[collection_name] = collection_data
        
    # Ghi ra file JSON và sử dụng FirestoreEncoder để dịch thời gian
    with open(filename, "w", encoding="utf-8") as f:
        json.dump(all_data, f, ensure_ascii=False, indent=4, cls=FirestoreEncoder)
        
    print(f"\n✅ HOÀN TẤT! Toàn bộ Database đã được gộp và lưu vào file: {filename}")

# Chạy hàm
export_all_to_single_file()