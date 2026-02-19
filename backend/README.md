# Simple Backend (Node.js + Express + Mesibo)

Backend phục vụ app **Simple**: chat, voice call, video call qua **Mesibo**.  
Backend chỉ dùng để **tạo user Mesibo và cấp token**; chat/call thực tế do Mesibo Real-time API (SDK trên Flutter) xử lý.

## Yêu cầu

- Node.js 18+
- Tài khoản [Mesibo Console](https://console.mesibo.com) để lấy **App Token**

## Cài đặt

```bash
cd backend
npm install
cp .env.example .env
```

Chỉnh `.env`:

- `MESIBO_APP_TOKEN`: App Token từ [Mesibo Console](https://console.mesibo.com) (bảo mật, chỉ dùng ở server).
- `MESIBO_APP_ID`: App ID cho token (Flutter thường dùng package name, ví dụ `com.simple.messenger`).
- `PORT`: Cổng chạy server (mặc định 3000).

## Chạy

```bash
npm start
# hoặc dev với auto-reload
npm run dev
```

Server chạy tại `http://localhost:3000`.

## API

### 1. Đăng nhập / Lấy Mesibo token (cho chat, call, video)

**POST** `/api/auth/login`

Body (JSON):

```json
{
  "phone": "0912345678",
  "name": "Tên hiển thị"
}
```

Trả về (thành công):

```json
{
  "success": true,
  "uid": 12345,
  "address": "0912345678",
  "token": "cn9cvk6gnm15e7lrjb2k7ggggax5h90n...",
  "appId": "com.simple.messenger"
}
```

- **token**: Dùng trong Flutter với Mesibo SDK (`setAccessToken(token)`) để bật chat, voice call, video call.
- **uid**, **address**: Dùng để nhắn tin / gọi với user khác (peer address hoặc uid).

### 2. Lấy lại Mesibo token (theo SĐT/address)

**POST** `/api/auth/mesibo-token`

Body:

```json
{
  "address": "0912345678"
}
```

hoặc `"phone": "0912345678"`. Trả về cùng format như `login` (success, uid, address, token, appId).

### 3. Cập nhật profile Mesibo (tên, ảnh, status)

**POST** `/api/user/profile`

Body:

```json
{
  "address": "0912345678",
  "name": "Tên mới",
  "image": "https://example.com/avatar.jpg",
  "status": "Đang bận"
}
```

Có thể dùng `uid` thay cho `address`.

### 4. Health check

**GET** `/health` → `{ "ok": true, "service": "simple-backend", "mesibo": true }`

## Tích hợp Flutter (Mesibo)

1. Thêm package Mesibo cho Flutter (xem [Mesibo Flutter](https://github.com/mesibo/mesibo-flutter-sdk) hoặc docs Mesibo).
2. Sau khi login/register trong app, gọi backend:
   - `POST /api/auth/login` với `phone` (+ `name` tùy chọn).
3. Nhận `token` (và `uid`, `address`) từ response.
4. Trong Flutter, init Mesibo với token:
   - `Mesibo.setAccessToken(token)` (hoặc API tương đương trong SDK).
5. Dùng Mesibo SDK để:
   - **Chat**: gửi/nhận tin nhắn (peer = address hoặc uid của user khác).
   - **Voice / Video call**: WebRTC qua Mesibo (SDK có sẵn API gọi).

**Lưu ý**: App token Mesibo chỉ để trên backend; Flutter chỉ dùng **user token** (trường `token` trả về từ `/api/auth/login` hoặc `/api/auth/mesibo-token`).
