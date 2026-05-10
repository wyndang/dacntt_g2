# Hướng dẫn Khởi chạy Hệ thống Adaptive Learning

Tài liệu này hướng dẫn chi tiết các bước để khởi chạy cả Backend (FastAPI) và Frontend (Flutter/Android).

---

## Phần A: Backend (FastAPI)

### 1. Chuẩn bị môi trường
Yêu cầu: Đã cài đặt Python 3.9+.

```bash
# Di chuyển vào thư mục backend
cd backend

# Tạo môi trường ảo
python -m venv venv

# Kích hoạt môi trường ảo
# Windows:
venv\Scripts\activate
# macOS/Linux:
source venv/bin/activate
```

### 2. Cài đặt thư viện
```bash
pip install -r requirements.txt
```

### 3. Cấu hình Biến môi trường
1. Tạo file `.env` từ file mẫu: `cp .env.example .env` (hoặc copy-paste thủ công).
2. Mở file `.env` và điền:
   - `FIREBASE_SERVICE_ACCOUNT_PATH`: Đường dẫn tuyệt đối đến file JSON key của Firebase Admin SDK.
   - `GEMINI_API_KEY`: API Key lấy từ [Google AI Studio](https://aistudio.google.com/).

### 4. Chạy Server
```bash
# Chạy với uvicorn
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```
- **Swagger UI**: Xem và test API tại [http://localhost:8000/docs](http://localhost:8000/docs)

---

## Phần B: Frontend (Mobile App) & Thiết bị giả lập

### 1. Cấu hình URL API (QUAN TRỌNG)
Trong code Flutter/Kotlin của bạn, khi gọi API từ máy ảo Android (AVD):
- **KHÔNG** dùng `localhost` hay `127.0.0.1`.
- **PHẢI** dùng IP: `http://10.0.2.2:8000`. 
  *(Đây là địa chỉ đặc biệt để máy ảo Android hiểu rằng nó đang kết nối tới localhost của máy tính thực).*

### 2. Mở dự án và Cài đặt
1. Mở thư mục dự án `dacntt_adaptive_learning` bằng **Android Studio**.
2. Đợi IDE nhận diện dự án Flutter/Android.
3. Chạy lệnh sau trong terminal của Android Studio để đồng bộ dependencies:
   ```bash
   flutter pub get
   ```

### 3. Khởi động Máy ảo (AVD)
1. Trong Android Studio, mở **Device Manager** (thường ở góc trên bên phải hoặc menu `Tools -> Device Manager`).
2. Chọn một máy ảo (ví dụ: Pixel 6 API 33) và nhấn nút **Play** (tam giác xanh) để khởi động.

### 4. Chạy Ứng dụng
1. Sau khi máy ảo đã lên nguồn, chọn thiết bị đó ở thanh toolbar phía trên của Android Studio.
2. Nhấn nút **Run** (biểu tượng tam giác xanh lá cây) hoặc nhấn `Shift + F10`.
3. Ứng dụng sẽ được build và cài đặt lên máy ảo.

---

## Các Tính năng đã triển khai:
1. **Adaptive Learning**: Thuật toán SM-2 tự động tính toán lịch ôn tập (Again, Hard, Good, Easy).
2. **AI Engine**: Kết nối Gemini 1.5 Flash để tạo bài Placement Test, đánh giá trình độ CEFR, và tạo Daily Challenge cá nhân hóa.
3. **Cron Jobs**: Tự động reset Daily Quests và cập nhật Streak vào lúc 00:00 mỗi ngày.
4. **Chatbot**: Hỗ trợ giải thích ngữ pháp và từ vựng 24/7 qua AI.
5. **Firestore Optimization**: Cấu trúc dữ liệu tối ưu giúp giảm chi phí Read/Write.
