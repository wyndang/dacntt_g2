import os
from fastapi import APIRouter, BackgroundTasks, HTTPException
from pydantic import BaseModel, EmailStr
from fastapi_mail import FastMail, MessageSchema, ConnectionConfig, MessageType

# Tạo Router thay vì tạo FastAPI app mới
router = APIRouter()

# ==========================================
# CẤU HÌNH EMAIL 
# ==========================================
EMAIL_SENDER = "nguyendangnhuquynh9a66@gmail.com" 
EMAIL_PASSWORD = "wrxkvrthedukegba" 

conf = ConnectionConfig(
    MAIL_USERNAME=EMAIL_SENDER,
    MAIL_PASSWORD=EMAIL_PASSWORD,
    MAIL_FROM=EMAIL_SENDER,
    MAIL_PORT=465, # Cổng SSL của Google
    MAIL_SERVER="smtp.gmail.com",
    MAIL_STARTTLS=False,
    MAIL_SSL_TLS=True,
    USE_CREDENTIALS=True,
    VALIDATE_CERTS=True
)

class ReceiptRequest(BaseModel):
    email: EmailStr
    user_name: str
    item_name: str
    price: str
    transaction_id: str

# ==========================================
# API ENDPOINT GỬI BIÊN LAI (HÓA ĐƠN)
# ==========================================
@router.post("/api/send-receipt")
async def send_receipt(request: ReceiptRequest, background_tasks: BackgroundTasks):
    try:
        html_content = f"""
        <div style="font-family: Arial, sans-serif; padding: 20px; color: #333;">
            <h2 style="color: #00B0FF;">Thanh toán thành công! 🎉</h2>
            <p>Xin chào <strong>{request.user_name}</strong>,</p>
            <p>Cảm ơn bạn đã tin tưởng và sử dụng dịch vụ của <strong>Adaptive Learning</strong>. Dưới đây là biên lai giao dịch của bạn:</p>
            
            <div style="background-color: #f9f9f9; padding: 15px; border-radius: 8px; margin: 20px 0;">
                <p><strong>Mã giao dịch:</strong> {request.transaction_id}</p>
                <p><strong>Sản phẩm/Dịch vụ:</strong> {request.item_name}</p>
                <p><strong>Tổng thanh toán:</strong> <span style="color: #FFD700; font-weight: bold; font-size: 16px;">{request.price}</span></p>
            </div>
            
            <p>Tài khoản của bạn đã được cập nhật thành công. Vui lòng mở lại ứng dụng để kiểm tra số dư hoặc đặc quyền VIP.</p>
            <p>Chúc bạn có những giờ học tập hiệu quả!</p>
            <hr style="border-top: 1px solid #eee;" />
            <p style="font-size: 12px; color: #888;">Đây là email tự động, vui lòng không trả lời.</p>
        </div>
        """

        message = MessageSchema(
            subject=f"Biên lai giao dịch: {request.item_name} - Adaptive Learning",
            recipients=[request.email],
            body=html_content,
            subtype=MessageType.html
        )

        fm = FastMail(conf)
        background_tasks.add_task(fm.send_message, message)

        return {
            "status": "success", 
            "message": f"Yêu cầu gửi biên lai tới {request.email} đang được xử lý."
        }

    except Exception as e:
        print(f"Lỗi gửi email: {e}")
        raise HTTPException(status_code=500, detail="Không thể gửi email lúc này.")