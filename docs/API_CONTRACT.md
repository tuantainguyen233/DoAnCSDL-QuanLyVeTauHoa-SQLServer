# HỢP ĐỒNG GIAO TIẾP API BACKEND – FRONTEND (`API_CONTRACT.md`)

- **Đề tài:** Hệ thống CSDL Quản lý Vé Tàu Hỏa Đường Dài theo Nhiều Chặng (mô phỏng `dsvn.vn`) – Đồ án CSDL (`DC3HT53`), Nhóm 10 (75DCHT22 – UTT).
- **Phạm vi:** Hợp đồng giao tiếp thống nhất giữa **Backend REST API ExpressJS** (Phần 5 – Trương Thế Sơn) và **Frontend Web ReactJS** (Phần 6 – Phạm Quang Tùng).
- **Base URL mặc định:** `http://localhost:5000/api` (kiểm tra sống: `GET http://localhost:5000/health`).
- **Nguồn đối chiếu:** [`server/src/routes/api.js`](../server/src/routes/api.js), [`server/src/controllers/`](../server/src/controllers/), [`docs/SQL_CONTRACT.md`](./SQL_CONTRACT.md), [`client/src/services/api.js`](../client/src/services/api.js).

---

## 1. Quy ước chung

### 1.1. Khung JSON phản hồi thống nhất
Mọi API đều trả về đúng 4 trường:

```json
{
  "success": true,
  "data": {},
  "error_code": null,
  "message": "Mô tả kết quả"
}
```

Khi có lỗi (`HTTP 400 / 401 / 403 / 409 / 500`):

```json
{
  "success": false,
  "data": null,
  "error_code": "ERR_GHE_DA_GIU",
  "message": "Chỗ ngồi trên chặng này đã có người giữ hoặc đặt."
}
```

### 1.2. Header bắt buộc
| Header | Áp dụng | Định dạng / Ghi chú |
|---|---|---|
| `Content-Type` | Mọi request có JSON body | `application/json` |
| `Authorization` | Các endpoint yêu cầu đăng nhập | `Bearer <jwt_token>` (lấy từ `POST /api/auth/login`) |
| `Idempotency-Key` | `POST /api/payments` | Chuỗi duy nhất cho mỗi lần thanh toán (chống thu lặp `BR10`) |

### 1.3. Tổng hợp 14 Endpoint & Phân quyền (`A01–A04`)
| STT | Method & Endpoint | Quyền truy cập | Chức năng / SP gọi phía sau |
|---|---|---|---|
| 1 | `POST /api/auth/register` | Công khai | Đăng ký tài khoản hành khách (`A04`) |
| 2 | `POST /api/auth/login` | Công khai | Đăng nhập, cấp JWT (`A01–A04`) |
| 3 | `GET /api/stations` | Công khai | Nạp danh mục ga hoạt động |
| 4 | `GET /api/trips/search` | Công khai | Tìm chuyến tàu `MO_BAN` theo cặp ga & ngày |
| 5 | `GET /api/trips/:id/seats` | Công khai | Sơ đồ toa/ghế động theo chặng (`sp_tim_cho_trong`) |
| 6 | `POST /api/holds` | `A03`, `A04` | Giữ chỗ tạm 10 phút & chụp giá (`sp_tao_giu_cho`) |
| 7 | `POST /api/payments` | `A03`, `A04` | Xác nhận thanh toán (`sp_xac_nhan_thanh_toan`) |
| 8 | `GET /api/orders/my` | `A03`, `A04` | Tra cứu đơn của tôi (`A04`) hoặc theo `ma_ve` (`A03`) |
| 9 | `POST /api/refunds` | `A03`, `A04` | Hoàn vé theo mốc 24h/4h (`sp_hoan_ve`) |
| 10 | `POST /api/exchanges` | `A03` | Đổi vé nguyên tử tại quầy (`sp_doi_ve`) |
| 11 | `POST /api/checkin` | `A03` | Soát vé lên tàu (`sp_soat_ve`) |
| 12 | `POST /api/shifts/open` | `A03` | Mở ca bán vé tại ga (`sp_mo_ca`) |
| 13 | `POST /api/shifts/close` | `A03` | Đóng & đối soát ca bán vé (`sp_dong_ca`) |
| 14 | `GET /api/reports` | `A01`, `A02` | Báo cáo doanh thu & lấp đầy đoạn (2 Views) |

### 1.4. Bảng mã lỗi chuẩn (`error_code`)
| `error_code` | HTTP | Ngữ cảnh phát sinh |
|---|---|---|
| `ERR_UNAUTHORIZED` | `401` | Thiếu header `Authorization: Bearer ...` |
| `ERR_INVALID_TOKEN` | `401` | JWT sai hoặc hết hạn |
| `ERR_LOGIN_FAILED` | `401` | Sai tên đăng nhập, sai mật khẩu hoặc tài khoản bị `KHOA` |
| `ERR_FORBIDDEN` | `403` | Vai trò JWT không được phép gọi endpoint |
| `ERR_MISSING_REQUEST_KEY` | `400` | Gọi `POST /api/payments` thiếu `Idempotency-Key` / `request_key` |
| `ERR_HET_HAN_TTL` | `400` | Thanh toán sau mốc 10 phút giữ chỗ (`BR04` / T06) |
| `ERR_QUA_HAN_HOAN_4H` | `400` | Hoàn vé dưới 4 giờ trước giờ tàu rời ga đi (`BR11` / T10) |
| `ERR_GHE_DA_GIU` | `409` | Trùng đoạn trên `pk_giu_cho_doan` (`BR02` / T04, T05) |
| `ERR_TRUNG_REQUEST_KEY` | `409` | Trùng `request_key` thanh toán (`BR10` / T07) |
| `ERR_CA_DANG_MO` | `409` | Nhân viên `A03` mở quá 01 ca `DANG_MO` (`BR14` / T13) |
| `ERR_DUPLICATE_DATA` | `409` | Trùng `ten_dang_nhap`, `sdt` hoặc `email` |
| `ERR_INTERNAL_SERVER` | `500` | Lỗi hệ thống hoặc lỗi nghiệp vụ khác từ SQL Server |

---

## 2. Đặc tả chi tiết 14 Endpoint & Mock JSON

### 2.1. `POST /api/auth/register` (UC01)
- **Request Body:**
```json
{
  "ten_dang_nhap": "khach_03",
  "mat_khau": "123456",
  "ho_ten": "Phạm Quang Tùng",
  "sdt": "0988112233",
  "email": "tungpq@demo.vn"
}
```
- **Response `201 Created` (Mock JSON):**
```json
{
  "success": true,
  "data": {
    "id": 7,
    "ten_dang_nhap": "khach_03",
    "ho_ten": "Phạm Quang Tùng",
    "vai_tro": "A04"
  },
  "error_code": null,
  "message": "Đăng ký tài khoản hành khách thành công."
}
```

### 2.2. `POST /api/auth/login` (UC01)
- **Request Body:**
```json
{
  "ten_dang_nhap": "khach_01",
  "mat_khau": "123456"
}
```
- **Response `200 OK` (Mock JSON):**
```json
{
  "success": true,
  "data": {
    "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
    "user": {
      "id": 5,
      "ten_dang_nhap": "khach_01",
      "ho_ten": "Nguyễn Minh Đức",
      "vai_tro": "A04"
    }
  },
  "error_code": null,
  "message": "Đăng nhập thành công."
}
```

### 2.3. `GET /api/stations` (UC08)
- **Response `200 OK` (Mock JSON):**
```json
{
  "success": true,
  "data": [
    { "id": 1, "ma_ga": "HN", "ten_ga": "Ga Hà Nội", "ten_tinh": "TP. Hà Nội", "dia_chi": "120 Lê Duẩn, TP. Hà Nội" },
    { "id": 7, "ma_ga": "DN", "ten_ga": "Ga Đà Nẵng", "ten_tinh": "TP. Đà Nẵng", "dia_chi": "791 Hải Phòng, TP. Đà Nẵng" },
    { "id": 10, "ma_ga": "SG", "ten_ga": "Ga Sài Gòn", "ten_tinh": "TP. Hồ Chí Minh", "dia_chi": "01 Nguyễn Thông, TP. Hồ Chí Minh" }
  ],
  "error_code": null,
  "message": "OK"
}
```

### 2.4. `GET /api/trips/search?ga_di_id=1&ga_den_id=7&ngay_di=2026-12-24` (UC08)
- **Query Params:** `ga_di_id` (`BIGINT`), `ga_den_id` (`BIGINT`), `ngay_di` (`YYYY-MM-DD`).
- **Response `200 OK` (Mock JSON):**
```json
{
  "success": true,
  "data": [
    {
      "id": 1,
      "mac_tau": "SE1",
      "ngay_khoi_hanh": "2026-12-24",
      "trang_thai": "MO_BAN",
      "gio_roi_ga_di": "2026-12-24T19:30:00+07:00",
      "gio_den_ga_den": "2026-12-25T10:50:00+07:00",
      "cu_ly_km": 791
    }
  ],
  "error_code": null,
  "message": "OK"
}
```

### 2.5. `GET /api/trips/:id/seats?ga_di_id=1&ga_den_id=7` (UC08)
- **Response `200 OK` (Mock JSON từ `sp_tim_cho_trong`):**
  *Lưu ý:* `trang_thai_cho` gồm 4 giá trị `TRONG`, `DA_GIU`, `DA_BAN`, `BAO_TRI`; `so_khoang = NULL` là toa ghế ngồi phẳng, `so_khoang != NULL` là toa giường nằm theo khoang/tầng.
```json
{
  "success": true,
  "data": [
    {
      "chuyen_tau_id": 1,
      "so_thu_tu_toa": 1,
      "toa_xe_id": 1,
      "ma_toa": "TOA-NMDH-01",
      "ten_toa": "Toa 1 - Ngồi mềm điều hòa",
      "hang_cho_id": 1,
      "ma_hang": "NMDH",
      "ten_hang": "Ngồi mềm điều hòa",
      "cho_ngoi_id": 1,
      "so_cho": "01",
      "so_khoang": null,
      "tang_giuong": null,
      "he_so_tang": 1.0,
      "so_km": 791,
      "gia_tam_tinh_nguoi_lon": 633000,
      "trang_thai_cho": "TRONG"
    },
    {
      "chuyen_tau_id": 1,
      "so_thu_tu_toa": 2,
      "toa_xe_id": 2,
      "ma_toa": "TOA-BnL-01",
      "ten_toa": "Toa 2 - Giường khoang 6",
      "hang_cho_id": 2,
      "ma_hang": "BnL",
      "ten_hang": "Giường khoang 6 BnL",
      "cho_ngoi_id": 7,
      "so_cho": "01",
      "so_khoang": 1,
      "tang_giuong": 1,
      "he_so_tang": 1.15,
      "so_km": 791,
      "gia_tam_tinh_nguoi_lon": 1001000,
      "trang_thai_cho": "DA_BAN"
    }
  ],
  "error_code": null,
  "message": "OK"
}
```

### 2.6. `POST /api/holds` (UC09 – `A03`, `A04`)
- **Request Body:**
```json
{
  "chuyen_tau_id": 1,
  "ga_di_id": 1,
  "ga_den_id": 7,
  "ho_ten_nguoi_dat": "Nguyễn Minh Đức",
  "sdt_lien_he": "0912345678",
  "email": "duc.sv@demo.edu.vn",
  "kenh_ban": "ONLINE",
  "ca_ban_ve_id": null,
  "danh_sach_ve_json": [
    {
      "cho_ngoi_id": 8,
      "doi_tuong_id": 2,
      "ho_ten_hk": "Nguyễn Minh Đức",
      "loai_giay_to": "THE_SV",
      "so_giay_to": "SV20250001",
      "ngay_sinh_hk": null
    }
  ]
}
```
- **Response `201 Created` (Mock JSON):**
```json
{
  "success": true,
  "data": [
    {
      "don_dat_ve_id": 8,
      "ma_don": "DDV-20261221-A1B2C3D4",
      "kenh_ban": "ONLINE",
      "ca_ban_ve_id": null,
      "tong_tien": 901000,
      "het_han_luc": "2026-12-21T22:45:00+07:00",
      "trang_thai": "GIU_CHO",
      "tao_luc": "2026-12-21T22:35:00+07:00"
    }
  ],
  "error_code": null,
  "message": "Giữ chỗ thành công trong 10 phút."
}
```

### 2.7. `POST /api/payments` (UC10 – `A03`, `A04`)
- **Header:** `Idempotency-Key: req-1797867000-abc123`
- **Request Body:**
```json
{
  "don_id": 8,
  "phuong_thuc": "VIETQR",
  "request_key": "req-1797867000-abc123",
  "ca_id": null
}
```
- **Response `200 OK` (Mock JSON):**
```json
{
  "success": true,
  "data": [
    {
      "don_dat_ve_id": 8,
      "ma_don": "DDV-20261221-A1B2C3D4",
      "phuong_thuc": "VIETQR",
      "so_tien": 901000,
      "trang_thai_don": "DA_THANH_TOAN"
    }
  ],
  "error_code": null,
  "message": "Thanh toán và xuất vé thành công."
}
```

### 2.8. `GET /api/orders/my` (UC12 – `A03`, `A04`)
- **Query Params:** `ma_ve` (tùy chọn; dành cho `A03` tra cứu bất kỳ vé nào tại quầy).
- **Response `200 OK` (Mock JSON – đối với `A04`):**
```json
{
  "success": true,
  "data": [
    {
      "don_id": 1,
      "ma_don": "DDV-SE1-001",
      "tong_tien": 901000,
      "trang_thai_don": "DA_THANH_TOAN",
      "het_han_luc": "2026-12-21T21:45:00+07:00",
      "tao_luc": "2026-12-21T21:30:00+07:00",
      "ve_id": 1,
      "ma_ve": "VE-SE1-001",
      "ho_ten_hk": "Nguyễn Minh Đức",
      "gia_ve": 901000,
      "trang_thai_ve": "DA_XUAT"
    }
  ],
  "error_code": null,
  "message": "OK"
}
```

### 2.9. `POST /api/refunds` (UC13 – `A03`, `A04`)
- **Request Body:**
```json
{
  "ve_id": 1,
  "ly_do": "Thay đổi kế hoạch cá nhân",
  "ca_id": null
}
```
- **Response `200 OK` (Mock JSON):**
```json
{
  "success": true,
  "data": [
    {
      "ve_id": 1,
      "trang_thai": "DA_HUY",
      "ty_le_phi": 10.0,
      "phi_phat": 90000,
      "tien_hoan_tra": 811000
    }
  ],
  "error_code": null,
  "message": "Hoàn vé thành công."
}
```

### 2.10. `POST /api/exchanges` (UC14 – Chỉ `A03`)
- **Request Body:**
```json
{
  "ve_cu_id": 2,
  "chuyen_tau_moi_id": 1,
  "cho_ngoi_moi_id": 8,
  "ga_di_moi_id": 7,
  "ga_den_moi_id": 10,
  "ca_id": 1,
  "ly_do": "Đổi chỗ tại quầy"
}
```
- **Response `200 OK` (Mock JSON):**
```json
{
  "success": true,
  "data": [
    {
      "ve_cu_id": 2,
      "ve_moi_id": 11,
      "ma_ve_moi": "VE-SE1-011",
      "tien_chenh_lech": 0
    }
  ],
  "error_code": null,
  "message": "Đổi vé thành công."
}
```

### 2.11. `POST /api/checkin` (UC15 – Chỉ `A03`)
- **Request Body:**
```json
{
  "ma_ve": "VE-SE1-001"
}
```
- **Response `200 OK` (Mock JSON):**
```json
{
  "success": true,
  "data": [
    {
      "ve_id": 1,
      "ma_ve": "VE-SE1-001",
      "trang_thai": "DA_SOAT",
      "soat_ve_luc": "2026-12-24T19:05:00+07:00"
    }
  ],
  "error_code": null,
  "message": "Soát vé thành công."
}
```

### 2.12. `POST /api/shifts/open` (UC16 – Chỉ `A03`)
- **Request Body:**
```json
{
  "ga_id": 1,
  "tien_dau_ca": 5000000
}
```
- **Response `201 Created` (Mock JSON):**
```json
{
  "success": true,
  "data": [
    {
      "ca_id": 1,
      "nhan_vien_id": 3,
      "ga_id": 1,
      "mo_ca_luc": "2026-12-21T08:00:00+07:00",
      "tien_dau_ca": 5000000,
      "trang_thai": "DANG_MO"
    }
  ],
  "error_code": null,
  "message": "Mở ca bán vé thành công."
}
```

### 2.13. `POST /api/shifts/close` (UC16 – Chỉ `A03`)
- **Request Body:**
```json
{
  "ca_id": 1,
  "tien_kiem_dem": 4878000
}
```
- **Response `200 OK` (Mock JSON):**
```json
{
  "success": true,
  "data": [
    {
      "ca_id": 1,
      "tien_dau_ca": 5000000,
      "tien_ky_vong": 4878000,
      "tien_kiem_dem": 4878000,
      "chenh_lech": 0,
      "trang_thai": "DA_DONG"
    }
  ],
  "error_code": null,
  "message": "Đóng và đối soát ca thành công."
}
```

### 2.14. `GET /api/reports` (UC17 – Chỉ `A01`, `A02`)
- **Response `200 OK` (Mock JSON):**
```json
{
  "success": true,
  "data": {
    "doanh_thu": [
      {
        "mac_tau": "SE1",
        "so_ve": 4,
        "tong_thanh_toan": 4742000,
        "tien_chenh_lech": 0,
        "tien_hoan_tra": 0,
        "doanh_thu_rong": 4742000
      }
    ],
    "lap_day_doan": [
      {
        "chuyen_tau_id": 1,
        "thu_tu_doan": 1,
        "chang": "Ga Hà Nội → Ga Nam Định",
        "so_cho_da_giu_ban": 4,
        "tong_cho": 17,
        "ty_le_lap_day": 23.53
      }
    ]
  },
  "error_code": null,
  "message": "OK"
}
```

---

## 3. Ghi chú tích hợp giữa Backend & Frontend khi ghép chạy thật
1. **Chuyển chế độ trên Frontend (`client/.env`):**
   - Phát triển độc lập dùng Mock JSON: `VITE_USE_MOCK=true`
   - Nối ExpressJS + SQL Server thật: `VITE_API_BASE_URL=http://localhost:5000/api` và `VITE_USE_MOCK=false`
2. **Điểm đồng bộ kỹ thuật đang cần rà khớp giữa `server/` và `database/`:**
   - Trong `bookingController.createHold`, truyền tham số `@hanh_khach_json` và `@nguoi_dat_id` cho khớp đúng khai báo của `dbo.sp_tao_giu_cho` (`database/02_procedures_triggers/sp_tao_giu_cho.sql`).
   - Trong `bookingController.getMyOrders`, có thể `JOIN` thêm `chuyen_tau`, `ga_tau`, `toa_xe`, `cho_ngoi` để màn hình *Vé của tôi* hiển thị đầy đủ tên ga và số ghế từ API thật.
