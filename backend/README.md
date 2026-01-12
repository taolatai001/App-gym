## Gym Manager Backend (MoMo TEST + Chatbot)

### 1) Cài đặt
```bash
cd momo_backend_final
npm i
cp .env.example .env
# thêm serviceAccountKey.json (Firebase Admin) vào cùng thư mục
node index.js
```

### 2) Ngrok (để MoMo gọi IPN)
```bash
ngrok http 4000
```
Copy URL `https://xxxxx.ngrok-free.app` vào `PUBLIC_BASE_URL` trong `.env`.

### 3) Test flow nhanh
1. Trong app, tạo `payments/{paymentId}` với `status=pending`, `userId`, `packageId`, `amount` (hoặc amount lấy từ packages).
2. Gọi backend:
   - `POST http://10.0.2.2:4000/momo/create` body: `{ "paymentId": "..." }`
3. Mở trang QR trên PC:
   - `http://localhost:4000/momo/pay/<paymentId>`
4. Dùng **MoMo Test app** + **MoMo TEST Account** để quét QR và thanh toán.
5. MoMo sẽ gọi `POST /momo/ipn` -> backend tự set `payments/<id>.status = paid` và tạo `registrations`.

### 4) Endpoints
- `POST /momo/create`
- `POST /momo/ipn`
- `GET|POST /momo/return`
- `GET /momo/pay/:paymentId`
- `POST /chat`
