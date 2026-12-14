# Frontend Web ReactJS – Phần 6 (Nhóm 10 – 75DCHT22)

Thư mục `client/` cài đặt 05 màn hình giao diện theo đề cương **Đồ án Cơ sở dữ liệu (DC3HT53)** sử dụng **ReactJS (Vite) + Ant Design + Axios + React Router**.

## Cấu trúc thư mục
- `src/pages/SearchAndSeatsPage.jsx` – Màn hình 1: Tìm chuyến & Sơ đồ toa/ghế xanh-vàng-đỏ động theo chặng
- `src/pages/CheckoutPage.jsx` – Màn hình 2: Giỏ vé đếm ngược 10 phút & Thanh toán VietQR / Tiền mặt
- `src/pages/MyTicketsPage.jsx` – Màn hình 3: Vé của tôi & Hoàn vé theo luật 24h/4h
- `src/pages/CounterShiftPage.jsx` – Màn hình 4: Quầy bán/đổi/soát vé & Mở/đóng ca bán vé (A03)
- `src/pages/DashboardPage.jsx` – Màn hình 5: Dashboard Doanh thu ròng & Tỷ lệ lấp đầy từng đoạn
- `src/components/SeatMapGrid.jsx` – Vẽ ghế phẳng (`so_khoang = NULL`) và khoang/tầng (`so_khoang != NULL`)
- `src/components/CountdownTimer.jsx` – Đồng hồ đếm ngược TTL 10 phút
- `src/services/api.js` – Đóng gói 14 REST API (chuyển được giữa Mock JSON và ExpressJS thật qua `.env`)

## Chạy thử trên máy cá nhân
```bash
cd client
npm install
npm run dev
```
Sau đó mở trình duyệt tại `http://localhost:5173`.
