from fastapi import APIRouter
from pydantic import BaseModel
import traceback

# Nhớ kiểm tra lại đường dẫn import này cho đúng với cấu trúc thư mục của bạn nhé
from app.services.ai_service import get_bot_response 

router = APIRouter()

# Đặt giá trị mặc định cho user_id để lỡ Flutter quên gửi thì Server cũng không sập
class ChatMessage(BaseModel):
    message: str
    user_id: str = "anonymous_user" 

# Đăng ký nhiều đường dẫn để "bắt bài" Flutter, đảm bảo hết lỗi 404
@router.post("/")
@router.post("/chat")
@router.post("/chat/")
async def chat_with_bot(request: ChatMessage):
    # In ra Terminal để bạn dễ debug xem Flutter có gửi data lên không
    print(f"👉 Dữ liệu Flutter gửi lên: {request.model_dump() if hasattr(request, 'model_dump') else request.dict()}")
    
    try:
        # Gọi hàm xử lý AI Chatbot
        bot_reply = await get_bot_response(request.message, request.user_id)
        
        print(f"👉 AI trả lời thành công: {bot_reply[:50]}...") # In ra 50 ký tự đầu tiên
        
        # Luôn trả về chuỗi JSON chứa key 'response' cho Flutter
        return {"response": bot_reply}
        
    except Exception as e:
        print("🔥 BÁO ĐỘNG ĐỎ: LỖI SẬP BACKEND TẠI ROUTER CHATBOT:")
        traceback.print_exc() # In chi tiết dòng code gây sập ra Terminal
        
        # Trả về câu xin lỗi thay vì văng lỗi 500
        return {"response": "Hệ thống AI đang khởi động lại hoặc bị quá tải. Bạn vui lòng đợi khoảng 1 phút rồi nhắn lại nhé!"}