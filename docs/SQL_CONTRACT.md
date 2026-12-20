# HỢP ĐỒNG KỸ THUẬT CSDL – BACKEND (`SQL_CONTRACT.md`)

- **Đề tài:** Hệ thống CSDL Quản lý Vé Tàu Hỏa Đường Dài theo Nhiều Chặng (mô phỏng `dsvn.vn`) – Đồ án CSDL (`DC3HT53`), Nhóm 10 (75DCHT22 – UTT).
- **Phạm vi:** Hợp đồng giao tiếp giữa **Microsoft SQL Server 2022 Developer** (`COMPATIBILITY_LEVEL = 160`, Phần 3 & Phần 4) và **Backend REST API ExpressJS** (`mssql`/tedious, Phần 5).
- **Nguồn chuẩn lược đồ:** Đối chiếu 100% theo 20 bảng 3NF trong [`database/00_shared_dev_setup.sql`](../database/00_shared_dev_setup.sql).

---

## 1. Quy ước gọi SQL Server từ ExpressJS (`mssql`/tedious)

### 1.1. Quản lý kết nối & giao dịch ACID
| Hạng mục | Quy ước bắt buộc | Lý do kỹ thuật |
|---|---|---|
| Cách gọi SP | Gọi thẳng `pool.request().input(...).execute('dbo.sp_...')` qua Connection Pool dùng chung. | Tối ưu kết nối, gom toàn bộ nghiệp vụ ghi lõi trong T-SQL. |
| Quản lý `TRANSACTION` | **ExpressJS KHÔNG bọc `sql.Transaction` bên ngoài.** Toàn bộ SP ghi dữ liệu tự bật `SET NOCOUNT ON; SET XACT_ABORT ON;` và tự quản lý `BEGIN TRAN` / `COMMIT` / `ROLLBACK`. | Tránh lỗi lệch `@@TRANCOUNT` khi SP gặp `THROW` hoặc tự `COMMIT` trạng thái hết hạn TTL trước khi ném lỗi. |
| Tái chạy SP/Trigger/View | Mọi đối tượng lập trình trong CSDL dùng `CREATE OR ALTER`. | Đảm bảo chạy `F5` nhiều lần trên SSMS không báo lỗi trùng đối tượng. |
| Ngữ cảnh Audit Log (`SESSION_CONTEXT`) | Mọi SP ghi dữ liệu nhận tham số `@nguoi_thuc_hien_id BIGINT = NULL` và thực thi ngay đầu SP:<br>`EXEC sys.sp_set_session_context @key = N'nguoi_thuc_hien_id', @value = @nguoi_thuc_hien_id, @read_only = 0;` | Ghi đè giá trị ở mỗi lượt gọi (kể cả khi `NULL`) giúp tránh rò rỉ ngữ cảnh user cũ trên kết nối tái sử dụng của Connection Pool để Trigger Audit ghi đúng `lich_su_audit.nguoi_thuc_hien_id`. |
| Chuẩn thời gian | Toàn bộ mốc thời gian vận hành dùng kiểu `DATETIMEOFFSET(0)` múi giờ `+07:00`, lấy giờ hệ thống bằng `SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00')`. Tính khoảng cách giờ bằng `DATEDIFF(SECOND, @now, @gio_di) / 3600.0` (hoặc `/ 60.0` cho phút). | Xử lý chính xác tàu chạy xuyên đêm qua nhiều ngày; ExpressJS nhận/trả chuẩn ISO-8601 có múi giờ `+07:00`. |
| Sinh mã `ma_don`, `ma_ve` (`VARCHAR(30) UNIQUE`) | **Cấm** dùng `MAX(id) + 1` hoặc `COUNT(*) + 1`. Dùng prefix + ngày/mác tàu + chuỗi ngẫu nhiên cắt từ `NEWID()` (bảo đảm độ dài `<= 30` ký tự) hoặc dùng `SEQUENCE` (`NEXT VALUE FOR`).<br>Ví dụ:<br>- `ma_don`: `'DDV-' + FORMAT(@now, 'yyyyMMdd') + '-' + LEFT(REPLACE(CAST(NEWID() AS VARCHAR(36)), '-', ''), 8)` (21 ký tự)<br>- `ma_ve`: `'VE-' + @mac_tau + '-' + LEFT(REPLACE(CAST(NEWID() AS VARCHAR(36)), '-', ''), 12)` (19–22 ký tự) | Tránh va chạm khóa duy nhất (`2627`) khi nhiều request đặt/đổi vé chạy đồng thời (Concurrency / Test T05). |

### 1.2. Khóa cứng mã trạng thái & hằng số (khớp `00_shared_dev_setup.sql`)

| Bảng.Cột | Giá trị hợp lệ (khóa cứng) | Ghi chú |
|---|---|---|
| `don_dat_ve.trang_thai` | `GIU_CHO`, `DA_THANH_TOAN`, `HET_HAN`, `DA_HUY` | **Không** dùng `CHO_THANH_TOAN`. |
| `don_dat_ve.kenh_ban` | `ONLINE`, `TAI_QUAY` | `TAI_QUAY` bắt buộc có `ca_ban_ve_id` đang `DANG_MO`. |
| `ve.trang_thai` | `GIU_CHO`, `DA_XUAT`, `DA_SOAT`, `DA_HUY`, `DA_DOI`, `HET_HAN` | Không xóa cứng (`DELETE`); chỉ chuyển trạng thái. |
| `ve.loai_giay_to` | `CCCD`, `HO_CHIEU`, `GIAY_KHAI_SINH`, `THE_SV` | Khớp `CHECK` bảng `ve`. |
| `thanh_toan.phuong_thuc` | `TIEN_MAT`, `VIETQR`, `CHUYEN_KHOAN`, `THE_NGAN_HANG` | Phủ đủ 4 phương thức thanh toán. |
| `thanh_toan.trang_thai` | `THANH_CONG`, `THAT_BAI`, `HOAN_TIEN` | Mặc định `THANH_CONG` khi xác nhận thành công. |
| `yeu_cau_hoan_doi.loai_yeu_cau` | `HOAN_VE`, `DOI_VE` | Tách bạch cột tiền theo ràng buộc `ck_ychd_tach_hach_toan`. |
| `chuyen_tau.trang_thai` | `CHUA_MO_BAN`, `MO_BAN`, `DONG_BAN`, `DANG_CHAY`, `HOAN_THANH`, `DA_HUY` | Chỉ cho đặt giữ chỗ / đổi sang chuyến có trạng thái `MO_BAN`. |
| `toa_xe.trang_thai`, `cho_ngoi.trang_thai` | `HOAT_DONG`, `BAO_TRI` | Ghế hoặc toa `BAO_TRI` không được phép đặt/đổi. |
| `ca_ban_ve.trang_thai` | `DANG_MO`, `DA_DONG` | Mỗi nhân viên chỉ có tối đa 1 ca `DANG_MO` (`uq_ca_ban_ve_dang_mo`). |

---

## 2. Công thức tính & làm tròn giá chuẩn (`BR08` & `BR13`)

### 2.1. Tính giá vé & Snapshot khi tạo vé (`BR08`)
- Phiên bản giá `phien_ban_gia` được chọn theo `(chuyen_tau.tuyen_id, toa_xe.hang_cho_id)` với điều kiện `trang_thai = 'HOAT_DONG'` và `chuyen_tau.ngay_khoi_hanh >= tu_ngay AND chuyen_tau.ngay_khoi_hanh < den_ngay`.
- Toàn bộ giá trị tiền tệ dùng kiểu `DECIMAL(18,0)` và được chụp cứng (Snapshot) vào bảng `ve` ngay lúc tạo vé:

```sql
-- 1. Cự ly chặng đi (km)
km = ltg_den.km_tich_luy - ltg_di.km_tich_luy

-- 2. Giá gốc thô (KHÔNG làm tròn hàng nghìn)
gia_goc = CAST(ROUND(km * don_gia_km * he_so_tang, 0) AS DECIMAL(18,0))

-- 3. Giá vé thực thu (làm tròn 1 lần duy nhất đến hàng nghìn VNĐ)
gia_ve = CAST(ROUND(gia_goc * (1 - ty_le_giam / 100.0), -3) AS DECIMAL(18,0))

-- 4. Số tiền giảm (nếu không giảm giá thì bằng 0 để tránh chênh lệch làm tròn âm/dương)
so_tien_giam = CASE WHEN ty_le_giam = 0 THEN 0 ELSE gia_goc - gia_ve END
```

> **Quy ước vé trẻ em dưới 6 tuổi (`TRE_EM_DUOI_6`, `chiem_cho = 0`, `ty_le_giam = 100.00`):**
> `cho_ngoi_id = NULL`, không chèn bản ghi vào `giu_cho_doan`, chụp cứng `gia_goc = 0`, `so_tien_giam = 0`, `gia_ve = 0`. Cột `phien_ban_gia_id` (NOT NULL) kế thừa theo `phien_ban_gia_id` của vé người lớn đi kèm trong cùng đơn (khớp dữ liệu mẫu `VE-SE1-004` và `VE-SE2-009`).

### 2.2. Tính phí hoàn vé / đổi vé & tách bạch hạch toán (`BR13`)
- Mốc thời gian tính khoảng cách: `so_gio_truoc_khoi_hanh = DATEDIFF(SECOND, @now, ltg_di.gio_di) / 3600.0` (tính theo giờ tàu chạy tại **ga đi của vé cũ**).

| Khoảng thời gian trước `ltg_di.gio_di` | Tỷ lệ phí (`ty_le_phi`) | Xử lý |
|---|---|---|
| `>= 24` giờ | `10.00` (%) | Cho phép hoàn/đổi |
| `>= 4` giờ đến `< 24` giờ | `20.00` (%) | Cho phép hoàn/đổi |
| `< 4` giờ (hoặc tàu đã chạy) | Không áp dụng | Chặn và `THROW 50003` (`ERR_QUA_HAN_HOAN_4H`) |

- **Công thức phí phạt & hạch toán trên `yeu_cau_hoan_doi`:**
  - `phi_phat = CAST(ROUND(gia_ve_cu * ty_le_phi / 100.0, -3) AS DECIMAL(18,0))`
  - **Hoàn vé (`HOAN_VE`):**
    - `tien_hoan_tra = gia_ve_cu - phi_phat`
    - `tien_chenh_lech = 0`
    - `ve_moi_id = NULL`
  - **Đổi vé (`DOI_VE`):**
    - `tien_hoan_tra = 0`
    - `tien_chenh_lech = (gia_ve_moi + phi_phat) - gia_ve_cu`
      - Giá trị `> 0`: khách phải trả thêm.
      - Giá trị `< 0`: hệ thống/nhân viên hoàn lại phần chênh lệch cho khách.
      - Giá trị `= 0`: không phát sinh thu/chi thêm.
    - `ve_moi_id = @ve_moi_id` (`ve_moi_id <> ve_cu_id`)

### 2.3. Bảng đối chứng nhanh với vé mẫu `VE-SE1-001`
*(Chặng HN → DN: `km = 791`, tuyến `BN_NAM` hạng `BnL`: `don_gia_km = 1.100 đ/km`, giường tầng 1: `he_so_tang = 1.15`, đối tượng `SINH_VIEN`: `ty_le_giam = 10.00%`)*

| Đại lượng | Phép tính | Giá trị chuẩn (VNĐ) |
|---|---|---:|
| `gia_goc` | `ROUND(791 * 1100 * 1.15, 0)` | `1.000.615` |
| `gia_ve` | `ROUND(1000615 * 0.90, -3)` = `ROUND(900553.5, -3)` | `901.000` |
| `so_tien_giam` | `1000615 - 901000` | `99.615` |
| `phi_phat` (hoàn `>= 24h`, `10%`) | `ROUND(901000 * 10.00 / 100.0, -3)` = `ROUND(90100, -3)` | `90.000` |
| `tien_hoan_tra` (hoàn `>= 24h`) | `901000 - 90000` | `811.000` |
| `tien_chenh_lech` (khi `HOAN_VE`) | Cố định `0` | `0` |

---

## 3. Đặc tả 06 Stored Procedure Phần 3

### 3.1. `dbo.sp_tim_cho_trong` (Tra cứu sơ đồ chỗ động theo chặng)

**Mục đích:** Trả về toàn bộ chỗ ngồi/giường của chuyến tàu theo cặp ga `(ga_di_id, ga_den_id)` kèm trạng thái thực tế (`TRONG`, `DA_GIU`, `DA_BAN`, `BAO_TRI`), số km chặng và giá tạm tính người lớn. SP chỉ đọc (read-only), không thay đổi dữ liệu.

#### Tham số đầu vào
| Tham số | Kiểu dữ liệu | Bắt buộc | Mặc định | Mô tả |
|---|---|:---:|---|---|
| `@chuyen_tau_id` | `BIGINT` | Có | — | ID chuyến tàu cần tra cứu |
| `@ga_di_id` | `BIGINT` | Có | — | ID ga đi thuộc lịch trình chuyến |
| `@ga_den_id` | `BIGINT` | Có | — | ID ga đến thuộc lịch trình chuyến (`thu_tu_ga_di < thu_tu_ga_den`) |
| `@hang_cho_id` | `BIGINT` | Không | `NULL` | Lọc theo hạng chỗ cụ thể; `NULL` để lấy tất cả các toa của chuyến |

#### Kết quả trả về (1 Result Set)
| Tên cột | Kiểu dữ liệu | Mô tả |
|---|---|---|
| `chuyen_tau_id` | `BIGINT` | ID chuyến tàu |
| `so_thu_tu_toa` | `INT` | Thứ tự toa trên chuyến (`chuyen_tau_toa_xe`) |
| `toa_xe_id` | `BIGINT` | ID toa xe |
| `ma_toa` | `VARCHAR(20)` | Mã toa (ví dụ `TOA-BnL-01`) |
| `ten_toa` | `NVARCHAR(100)` | Tên toa |
| `hang_cho_id` | `BIGINT` | ID hạng chỗ |
| `ma_hang` | `VARCHAR(20)` | Mã hạng (`NMDH`, `BnL`, `AnL`) |
| `ten_hang` | `NVARCHAR(100)` | Tên hạng chỗ |
| `cho_ngoi_id` | `BIGINT` | ID chỗ ngồi/giường |
| `so_cho` | `VARCHAR(10)` | Số ghế/giường |
| `so_khoang` | `INT NULL` | Số khoang (`NULL` với ghế ngồi) |
| `tang_giuong` | `TINYINT NULL` | Tầng giường `1..3` (`NULL` với ghế ngồi) |
| `he_so_tang` | `DECIMAL(4,2)` | Hệ số tầng |
| `so_km` | `INT` | Cự ly chặng `ltg_den.km_tich_luy - ltg_di.km_tich_luy` |
| `gia_tam_tinh_nguoi_lon` | `DECIMAL(18,0) NULL` | Giá tham chiếu cho `NGUOI_LON` (`ty_le_giam = 0`) theo công thức BR08; trả `NULL` nếu chưa có bảng giá hiệu lực cho ngày chạy |
| `trang_thai_cho` | `VARCHAR(20)` | Một trong 4 giá trị động: `BAO_TRI` (toa hoặc chỗ bảo trì), `DA_BAN` (có đoạn trùng với `het_han_luc IS NULL`), `DA_GIU` (có đoạn trùng còn hạn `het_han_luc > @now`), `TRONG` (còn lại, gồm cả trường hợp giữ chỗ đã quá hạn TTL) |

#### Quy tắc xử lý & Mã lỗi
- Kiểm tra tồn tại `chuyen_tau` (`50008`), kiểm tra `ga_di_id` và `ga_den_id` cùng thuộc `lich_trinh_ga` của chuyến và `thu_tu_ga_di < thu_tu_ga_den` (`50010`).
- Các đoạn giao nhau của chặng là `thu_tu_doan BETWEEN thu_tu_ga_di AND (thu_tu_ga_den - 1)`.
- Ghép `LEFT JOIN phien_ban_gia` đang `HOAT_DONG` khớp `ngay_khoi_hanh` để tính `gia_tam_tinh_nguoi_lon` (không báo lỗi nếu chưa có bảng giá để giao diện vẫn hiển thị sơ đồ ghế).
- Sắp xếp kết quả theo `so_thu_tu_toa ASC, cho_ngoi_id ASC`.

---

### 3.2. `dbo.sp_tao_giu_cho` (Đặt giữ chỗ đa chặng TTL 10 phút)

**Mục đích:** Tạo đơn đặt vé (`don_dat_ve`), chụp giá vé (`ve`) và khóa đoạn ghế (`giu_cho_doan`) trong một giao dịch ACID chống deadlock và chống bán trùng ghế.

#### Tham số đầu vào
| Tham số | Kiểu dữ liệu | Bắt buộc | Mặc định | Mô tả |
|---|---|:---:|---|---|
| `@chuyen_tau_id` | `BIGINT` | Có | — | ID chuyến tàu (phải ở trạng thái `MO_BAN`) |
| `@ga_di_id` | `BIGINT` | Có | — | ID ga đi |
| `@ga_den_id` | `BIGINT` | Có | — | ID ga đến |
| `@kenh_ban` | `VARCHAR(20)` | Có | — | `ONLINE` hoặc `TAI_QUAY` |
| `@nguoi_dat_id` | `BIGINT` | Không | `NULL` | ID tài khoản khách hàng (khi đặt online có đăng nhập) |
| `@ca_ban_ve_id` | `BIGINT` | Điều kiện | `NULL` | **Bắt buộc `NOT NULL` và ca phải `DANG_MO` khi `@kenh_ban = 'TAI_QUAY'`**; để `NULL` khi `ONLINE` |
| `@ho_ten_nguoi_dat` | `NVARCHAR(100)` | Có | — | Họ tên người đặt/liên hệ |
| `@sdt_lien_he` | `VARCHAR(15)` | Có | — | SĐT 10 số bắt đầu bằng `0` (khớp `CHECK`) |
| `@email` | `NVARCHAR(150)` | Không | `NULL` | Email nhận thông tin vé |
| `@hanh_khach_json` | `NVARCHAR(MAX)` | Có | — | Mảng JSON danh sách hành khách (ít nhất 1 phần tử) |
| `@ttl_phut` | `INT` | Không | `10` | Thời gian giữ chỗ theo phút (`> 0`, mặc định `10`) |
| `@nguoi_thuc_hien_id` | `BIGINT` | Không | `NULL` | ID người thao tác gán vào `SESSION_CONTEXT` cho Audit Log |

#### Cấu trúc & ví dụ JSON mẫu `@hanh_khach_json`
Mỗi phần tử trong mảng gồm: `cho_ngoi_id` (`BIGINT | null`), `doi_tuong_id` (`BIGINT`), `ho_ten_hk` (`NVARCHAR(100)`), `loai_giay_to` (`CCCD | HO_CHIEU | GIAY_KHAI_SINH | THE_SV`), `so_giay_to` (`VARCHAR(30) | null`), `ngay_sinh_hk` (`YYYY-MM-DD | null`).

```json
[
  {
    "cho_ngoi_id": 7,
    "doi_tuong_id": 1,
    "ho_ten_hk": "Nguyễn Văn An",
    "loai_giay_to": "CCCD",
    "so_giay_to": "001090001234",
    "ngay_sinh_hk": "1990-05-12"
  },
  {
    "cho_ngoi_id": null,
    "doi_tuong_id": 5,
    "ho_ten_hk": "Nguyễn Gia Huy",
    "loai_giay_to": "GIAY_KHAI_SINH",
    "so_giay_to": "KS-2023-0999",
    "ngay_sinh_hk": "2023-08-20"
  }
]
```
*(Trong dữ liệu mẫu `00_shared_dev_setup.sql`: `doi_tuong_id = 1` là `NGUOI_LON`, `doi_tuong_id = 5` là `TRE_EM_DUOI_6` có `chiem_cho = 0` nên `cho_ngoi_id = null`.)*

#### Kết quả trả về (2 Result Sets)
- **Result Set 1 – Thông tin đơn đặt vé:**
  `don_dat_ve_id`, `ma_don`, `kenh_ban`, `ca_ban_ve_id`, `tong_tien`, `het_han_luc`, `trang_thai` (`GIU_CHO`), `tao_luc`.
- **Result Set 2 – Danh sách vé vừa tạo:**
  `ve_id`, `ma_ve`, `cho_ngoi_id`, `doi_tuong_id`, `ho_ten_hk`, `phien_ban_gia_id`, `gia_goc`, `so_tien_giam`, `gia_ve`, `trang_thai` (`GIU_CHO`).

#### Quy tắc xử lý cốt lõi & Mã lỗi
1. Validate JSON (`ISJSON = 1`, mảng không rỗng), dữ liệu đầu vào (`@kenh_ban`, `@sdt_lien_he`, `@ttl_phut > 0`, không trùng `cho_ngoi_id` trong cùng mảng, `chiem_cho = 1` bắt buộc có `cho_ngoi_id`, `chiem_cho = 0` bắt buộc `cho_ngoi_id IS NULL`) → sai ném `50012`.
2. Nếu `@kenh_ban = 'TAI_QUAY'` bắt buộc `@ca_ban_ve_id IS NOT NULL` và ca tồn tại với `trang_thai = 'DANG_MO'` → sai ném `50021`.
3. Kiểm tra `chuyen_tau` tồn tại (`50008`), trạng thái `MO_BAN` (`50009`), chặng hợp lệ (`50010`) và giờ khởi hành tại ga đi chưa qua.
4. Kiểm tra **BR09**: nếu trong đơn có hành khách `TRE_EM_DUOI_6` (`chiem_cho = 0`) thì phải có ít nhất 1 hành khách chiếm chỗ (`NGUOI_LON` / người đi kèm hợp lệ theo BR09) trong cùng đơn → vi phạm ném `50006`.
5. **Khóa chống Deadlock:** Khóa các dòng `cho_ngoi` thuộc danh sách đặt theo thứ tự `cho_ngoi_id ASC` bằng `WITH (UPDLOCK, ROWLOCK)`. Kiểm tra ghế thuộc toa đã ghép vào chuyến (`chuyen_tau_toa_xe`, sai ném `50008`), và cả `toa_xe.trang_thai`, `cho_ngoi.trang_thai` đều `HOAT_DONG` (nếu `BAO_TRI` → ném `50007`).
6. **Lazy Cleanup trước khi chèn:** Tìm các đơn `GIU_CHO` có `giu_cho_doan` trùng `(chuyen_tau_id, cho_ngoi_id)` và `het_han_luc <= @now`; chuyển toàn bộ `don_dat_ve` và **toàn bộ `ve` thuộc đơn đó (kể cả vé trẻ em `< 6` tuổi có `cho_ngoi_id IS NULL`)** sang `HET_HAN`, sau đó xóa `giu_cho_doan` của các đơn hết hạn đó.
7. Tra `phien_ban_gia` hiệu lực theo ngày chạy chuyến (thiếu → ném `50011`), tính giá theo BR08, sinh `ma_don` và `ma_ve` không va chạm, chèn `don_dat_ve` → `ve` → `giu_cho_doan` (dùng `GENERATE_SERIES(thu_tu_ga_di, thu_tu_ga_den - 1)`).
8. Trong `CATCH`: nếu `ERROR_NUMBER() IN (2601, 2627)` trên `pk_giu_cho_doan` → `THROW 50001` (`ERR_GHE_DA_GIU`).

---

### 3.3. `dbo.sp_xac_nhan_thanh_toan` (Xác nhận thanh toán – Idempotent)

**Mục đích:** Ghi nhận chứng từ thanh toán (`thanh_toan`), phát hành vé (`DA_XUAT`), khóa vĩnh viễn đoạn ghế (`giu_cho_doan.het_han_luc = NULL`), hỗ trợ gọi lại an toàn (idempotent) qua `request_key`.

#### Tham số đầu vào
| Tham số | Kiểu dữ liệu | Bắt buộc | Mặc định | Mô tả |
|---|---|:---:|---|---|
| `@don_dat_ve_id` | `BIGINT` | Có | — | ID đơn đặt vé cần thanh toán |
| `@phuong_thuc` | `VARCHAR(30)` | Có | — | `TIEN_MAT`, `VIETQR`, `CHUYEN_KHOAN`, `THE_NGAN_HANG` |
| `@so_tien` | `DECIMAL(18,0)` | Có | — | Số tiền thanh toán (phải khớp `don_dat_ve.tong_tien`) |
| `@request_key` | `VARCHAR(100)` | Có | — | Khóa chống trùng giao dịch do Backend/cổng thanh toán sinh (UUID) |
| `@ca_ban_ve_id` | `BIGINT` | Điều kiện | `NULL` | **Bắt buộc `NOT NULL` và ca đang `DANG_MO` khi đơn có `kenh_ban = 'TAI_QUAY'`** (hoặc thanh toán tại quầy) |
| `@nguoi_thuc_hien_id` | `BIGINT` | Không | `NULL` | ID người thao tác gán vào `SESSION_CONTEXT` |

#### Cơ chế Idempotent qua `@request_key` & Xử lý quá hạn TTL
1. **Kiểm tra `request_key` trước:**
   - Nếu `thanh_toan` đã có dòng trùng `@request_key`:
     - **Cùng `@don_dat_ve_id`**: Trả về thành công bản ghi thanh toán hiện có với cột `da_xu_ly_truoc_do = 1` (`BIT`), không ghi trùng, không ném lỗi.
     - **Khác `@don_dat_ve_id`**: Ném `50004` (`ERR_TRUNG_REQUEST_KEY`).
2. **Khóa đơn đặt vé** (`WITH (UPDLOCK, ROWLOCK)`):
   - Không thấy đơn → `50008`.
   - Đơn không ở trạng thái `GIU_CHO` (ví dụ đã `DA_THANH_TOAN` bằng `request_key` khác, `HET_HAN`, `DA_HUY`) → `50009`.
3. **Kiểm tra ca bán vé:**
   - Nếu `don_dat_ve.kenh_ban = 'TAI_QUAY'` (hoặc `@ca_ban_ve_id IS NOT NULL`), bắt buộc `@ca_ban_ve_id IS NOT NULL` và ca phải ở trạng thái `DANG_MO` → vi phạm ném `50021`.
4. **Kiểm tra quá hạn TTL (`het_han_luc <= @now`):**
   - Cập nhật `don_dat_ve.trang_thai = 'HET_HAN'`.
   - Cập nhật **toàn bộ `ve` thuộc đơn** (gồm cả trẻ em `< 6` tuổi có `cho_ngoi_id IS NULL`) sang `trang_thai = 'HET_HAN'`.
   - Xóa toàn bộ `giu_cho_doan` của các vé thuộc đơn.
   - **`COMMIT TRANSACTION` để lưu bền vững trạng thái `HET_HAN` và giải phóng ghế trước, sau đó mới `THROW 50002` (`ERR_HET_HAN_TTL`).**
5. **Kiểm tra khớp số tiền & xác nhận:**
   - `@so_tien <> don_dat_ve.tong_tien` → `50013` (`ERR_SO_TIEN_KHONG_KHOP`).
   - Chèn `thanh_toan` (`trang_thai = 'THANH_CONG'`), cập nhật `don_dat_ve.trang_thai = 'DA_THANH_TOAN'`, toàn bộ `ve.trang_thai = 'DA_XUAT'`, và `giu_cho_doan.het_han_luc = NULL`. Trả về `da_xu_ly_truoc_do = 0`.

#### Kết quả trả về (2 Result Sets)
- **Result Set 1 – Chứng từ thanh toán & trạng thái đơn:**
  `thanh_toan_id`, `don_dat_ve_id`, `ma_don`, `ca_ban_ve_id`, `phuong_thuc`, `so_tien`, `request_key`, `trang_thai_thanh_toan`, `trang_thai_don`, `thanh_toan_luc`, `da_xu_ly_truoc_do` (`BIT`: `0` xử lý mới, `1` trả lại kết quả idempotent).
- **Result Set 2 – Danh sách vé đã xuất:**
  `ve_id`, `ma_ve`, `cho_ngoi_id`, `ho_ten_hk`, `gia_ve`, `trang_thai` (`DA_XUAT`).

---

### 3.4. `dbo.sp_hoan_ve` (Hoàn vé, tính phí & giải phóng đoạn ghế)

**Mục đích:** Xử lý hoàn 1 vé đã xuất trước giờ tàu chạy `>= 4` giờ, giải phóng `giu_cho_doan`, ghi chứng từ `yeu_cau_hoan_doi` loại `HOAN_VE`.

#### Tham số đầu vào
| Tham số | Kiểu dữ liệu | Bắt buộc | Mặc định | Mô tả |
|---|---|:---:|---|---|
| `@ve_id` | `BIGINT` | Có | — | ID vé cần hoàn |
| `@ly_do` | `NVARCHAR(255)` | Không | `NULL` | Lý do hoàn vé |
| `@ca_ban_ve_id` | `BIGINT` | Không | `NULL` | ID ca bán vé nếu xử lý tại quầy (nếu truyền thì phải `DANG_MO`) |
| `@nguoi_thuc_hien_id` | `BIGINT` | Không | `NULL` | ID nhân viên/người thực hiện (`nhan_vien_duyet_id` & `SESSION_CONTEXT`) |

#### Kết quả trả về (1 Result Set)
`yeu_cau_id`, `ve_cu_id`, `ma_ve`, `don_dat_ve_id`, `loai_yeu_cau` (`HOAN_VE`), `ty_le_phi`, `phi_phat`, `tien_hoan_tra`, `tien_chenh_lech` (`0`), `trang_thai_ve` (`DA_HUY`), `trang_thai_don`, `thuc_hien_luc`.

#### Quy tắc xử lý cốt lõi & Mã lỗi
1. Khóa dòng `ve` (`WITH (UPDLOCK, ROWLOCK)`): không tồn tại → `50008`.
2. Kiểm tra trạng thái vé: nếu `trang_thai = 'DA_SOAT'` → `50005` (`ERR_VE_DA_SOAT`); nếu khác `DA_XUAT` (như `GIU_CHO`, `DA_HUY`, `DA_DOI`, `HET_HAN`) → `50009`.
3. Kiểm tra ca nếu `@ca_ban_ve_id IS NOT NULL` phải `DANG_MO` → `50021`.
4. Kiểm tra mốc 4 giờ trước `lich_trinh_ga.gio_di` tại ga đi của vé: `< 4` giờ → `50003` (`ERR_QUA_HAN_HOAN_4H`).
5. **Kiểm tra `BR09` (`50006 ERR_VI_PHAM_TRE_EM_BR09`):** Nếu đang hoàn vé người lớn/vé chiếm chỗ (`cho_ngoi_id IS NOT NULL`), kiểm tra trong cùng `don_dat_ve_id` và `chuyen_tau_id`: nếu còn ít nhất 1 vé `TRE_EM_DUOI_6` (`cho_ngoi_id IS NULL`) đang ở trạng thái hiệu lực (`DA_XUAT`/`DA_SOAT`) mà việc hoàn vé này khiến không còn người lớn đi kèm (số vé người lớn hiệu lực còn lại `= 0`) → **chặn và `THROW 50006`** (phải hoàn vé trẻ em trước rồi mới hoàn vé người lớn).
6. Tính `ty_le_phi`, `phi_phat`, `tien_hoan_tra = gia_ve - phi_phat`, `tien_chenh_lech = 0`.
7. Xóa `giu_cho_doan WHERE ve_id = @ve_id`, cập nhật `ve.trang_thai = 'DA_HUY'`, chèn `yeu_cau_hoan_doi` (`HOAN_VE`, `ve_moi_id = NULL`).
8. **Đồng bộ trạng thái đơn:** Nếu **toàn bộ vé** thuộc `don_dat_ve_id` đều đã ở trạng thái `DA_HUY` hoặc `HET_HAN` → cập nhật `don_dat_ve.trang_thai = 'DA_HUY'`.

---

### 3.5. `dbo.sp_doi_ve` (Đổi chuyến / đổi chỗ / đổi chặng)

**Mục đích:** Đổi 1 vé đã xuất sang chuyến tàu / chỗ ngồi / chặng mới trong 1 giao dịch ACID, giải phóng đoạn ghế cũ, khóa đoạn ghế mới, phát hành vé mới (`DA_XUAT`) và hạch toán chênh lệch `+/-` trên `yeu_cau_hoan_doi`.

#### Tham số đầu vào
| Tham số | Kiểu dữ liệu | Bắt buộc | Mặc định | Mô tả |
|---|---|:---:|---|---|
| `@ve_cu_id` | `BIGINT` | Có | — | ID vé cũ cần đổi |
| `@chuyen_tau_moi_id` | `BIGINT` | Có | — | ID chuyến tàu mới (phải `MO_BAN`) |
| `@cho_ngoi_moi_id` | `BIGINT` | Có | — | ID chỗ ngồi mới (bắt buộc `NOT NULL`, trạng thái `HOAT_DONG`) |
| `@ga_di_moi_id` | `BIGINT` | Có | — | ID ga đi mới |
| `@ga_den_moi_id` | `BIGINT` | Có | — | ID ga đến mới |
| `@ly_do` | `NVARCHAR(255)` | Không | `NULL` | Lý do đổi vé |
| `@ca_ban_ve_id` | `BIGINT` | Không | `NULL` | ID ca bán vé nếu thực hiện tại quầy (nếu truyền phải `DANG_MO`) |
| `@nguoi_thuc_hien_id` | `BIGINT` | Không | `NULL` | ID nhân viên/người thực hiện (`nhan_vien_duyet_id` & `SESSION_CONTEXT`) |

#### Kết quả trả về (1 Result Set)
`yeu_cau_id`, `ve_cu_id`, `ma_ve_cu`, `ve_moi_id`, `ma_ve_moi`, `loai_yeu_cau` (`DOI_VE`), `gia_ve_cu`, `gia_ve_moi`, `ty_le_phi`, `phi_phat`, `tien_hoan_tra` (`0`), `tien_chenh_lech` (`> 0` thu thêm, `< 0` hoàn chênh lệch, `= 0` hòa), `thuc_hien_luc`.

#### Quy tắc xử lý cốt lõi & Mã lỗi
1. Khóa `ve` cũ (`WITH (UPDLOCK, ROWLOCK)`): không tồn tại → `50008`.
2. Kiểm tra trạng thái vé cũ: `DA_SOAT` → `50005`; khác `DA_XUAT` → `50009`. (Nhờ trạng thái đổi sang `DA_DOI` và ràng buộc `yeu_cau_hoan_doi.ve_cu_id UNIQUE`, mỗi vé chỉ được hoàn/đổi tối đa **1 lần**.)
3. **Kiểm tra `BR09` trên vé đổi:**
   - **Không cho đổi trực tiếp vé `TRE_EM_DUOI_6`** (`cho_ngoi_id IS NULL` hoặc `doi_tuong_khach.chiem_cho = 0`) → `THROW 50012` (`ERR_DU_LIEU_DAU_VAO`).
   - Nếu đổi vé người lớn **sang chuyến tàu khác** (`@chuyen_tau_moi_id <> ve_cu.chuyen_tau_id`) mà trong cùng `don_dat_ve_id` vẫn còn vé `TRE_EM_DUOI_6` có hiệu lực trên chuyến cũ và không còn người lớn nào khác ở lại chuyến cũ → **`THROW 50006`** (`ERR_VI_PHAM_TRE_EM_BR09`).
4. Kiểm tra ca bán vé (`50021` nếu truyền ca không hợp lệ), mốc `< 4` giờ trước `gio_di` của vé cũ (`50003`).
5. Kiểm tra chuyến tàu mới tồn tại (`50008`) & `MO_BAN` (`50009`), chặng mới hợp lệ (`50010`), chỗ ngồi mới thuộc chuyến mới (`50008`) & cả toa/chỗ `HOAT_DONG` (`50007`). Khóa `cho_ngoi_moi_id` (`WITH (UPDLOCK, ROWLOCK)`) và thực hiện Lazy Cleanup các giữ chỗ quá hạn trên ghế mới.
6. Tra `phien_ban_gia` hiệu lực cho chuyến & hạng chỗ mới (thiếu → `50011`), tính `gia_goc`, `gia_ve_moi`, `so_tien_giam` theo `doi_tuong_id` của vé cũ (giữ nguyên thông tin hành khách).
7. Xóa `giu_cho_doan` của `ve_cu_id`, cập nhật `ve_cu.trang_thai = 'DA_DOI'`.
8. Chèn `ve` mới (cùng `don_dat_ve_id`, `ma_ve` sinh không va chạm, `trang_thai = 'DA_XUAT'`), chèn `giu_cho_doan` cho vé mới với `het_han_luc = NULL` (nếu đụng `2601`/`2627` → `THROW 50001`).
9. Chèn `yeu_cau_hoan_doi` (`DOI_VE`, `ve_moi_id = @ve_moi_id`, `tien_hoan_tra = 0`, `tien_chenh_lech = (gia_ve_moi + phi_phat) - gia_ve_cu`).

---

### 3.6. `dbo.sp_soat_ve` (Soát vé lên tàu)

**Mục đích:** Xác nhận hành khách đã qua cửa soát vé tại ga/trên tàu, chống dùng lại vé đã soát.

#### Tham số đầu vào
| Tham số | Kiểu dữ liệu | Bắt buộc | Mặc định | Mô tả |
|---|---|:---:|---|---|
| `@ve_id` | `BIGINT` | Tùy chọn* | `NULL` | ID vé cần soát |
| `@ma_ve` | `VARCHAR(30)` | Tùy chọn* | `NULL` | Mã vé cần soát (quét QR / nhập mã) |
| `@nguoi_thuc_hien_id` | `BIGINT` | Không | `NULL` | ID nhân viên soát vé gán vào `SESSION_CONTEXT` |

*\*Bắt buộc truyền ít nhất 1 trong 2 tham số `@ve_id` hoặc `@ma_ve` (nếu cả 2 đều `NULL`/rỗng → `50012`; nếu truyền cả 2 thì phải trỏ cùng 1 vé, không khớp → `50008`).*

#### Kết quả trả về (1 Result Set)
`ve_id`, `ma_ve`, `don_dat_ve_id`, `chuyen_tau_id`, `mac_tau`, `ho_ten_hk`, `loai_giay_to`, `so_giay_to`, `ga_di_id`, `ga_den_id`, `cho_ngoi_id`, `trang_thai` (`DA_SOAT`), `soat_ve_luc`.

#### Quy tắc xử lý & Mã lỗi
- Khóa dòng `ve` (`WITH (UPDLOCK, ROWLOCK)`): không tìm thấy → `50008`.
- Nếu `trang_thai = 'DA_SOAT'` → `THROW 50005` (`ERR_VE_DA_SOAT`).
- Nếu `trang_thai <> 'DA_XUAT'` (`GIU_CHO`, `DA_HUY`, `DA_DOI`, `HET_HAN`) → `THROW 50009` (`ERR_TRANG_THAI_KHONG_HOP_LE`).
- Cập nhật `trang_thai = 'DA_SOAT'`, `soat_ve_luc = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00')`.

---

## 4. Khung tham số dự kiến cho 02 SP Phần 4 (Ca bán vé quầy)

*(Chốt khung giao diện để Phần 4 – Quản trị/Báo cáo và Phần 5 – ExpressJS đồng bộ ngay từ đầu.)*

### 4.1. `dbo.sp_mo_ca`
- **Tham số đầu vào:**
  - `@nhan_vien_id BIGINT` (bắt buộc – tài khoản `nguoi_dung` đang `HOAT_DONG`, vai trò phù hợp quầy vé)
  - `@ga_id BIGINT` (bắt buộc – ga đang `HOAT_DONG`)
  - `@tien_dau_ca DECIMAL(18,0) = 0` (`>= 0`)
  - `@nguoi_thuc_hien_id BIGINT = NULL`
- **Kết quả trả về:** `ca_ban_ve_id`, `nhan_vien_id`, `ga_id`, `mo_ca_luc`, `tien_dau_ca`, `trang_thai` (`DANG_MO`).
- **Mã lỗi chính:** `50020` (`ERR_CA_DA_MO` – khi nhân viên đã có ca `DANG_MO` hoặc bắt `2601` trên `uq_ca_ban_ve_dang_mo`), `50008` (`ERR_KHONG_TIM_THAY`), `50012` (`ERR_DU_LIEU_DAU_VAO`).

### 4.2. `dbo.sp_dong_ca`
- **Tham số đầu vào:**
  - `@ca_ban_ve_id BIGINT` (bắt buộc)
  - `@tien_kiem_dem DECIMAL(18,0)` (bắt buộc, `>= 0`)
  - `@nguoi_thuc_hien_id BIGINT = NULL`
- **Công thức đối soát tiền mặt trong ca:**
  - `tien_he_thong_du_kien = tien_dau_ca + tong_thu_tien_mat_thanh_toan - tong_tien_hoan_tra_tai_ca + tong_tien_chenh_lech_doi_ve_tai_ca`
  - `chenh_lech = tien_kiem_dem - tien_he_thong_du_kien` (`> 0`: thừa tiền; `< 0`: thiếu tiền; `= 0`: khớp).
- **Kết quả trả về:** `ca_ban_ve_id`, `nhan_vien_id`, `ga_id`, `mo_ca_luc`, `dong_ca_luc`, `tien_dau_ca`, `tien_he_thong_du_kien`, `tien_kiem_dem`, `chenh_lech`, `trang_thai` (`DA_DONG`).
- **Mã lỗi chính:** `50021` (`ERR_CA_KHONG_HOP_LE` – ca không tồn tại hoặc đã `DA_DONG`), `50012` (`ERR_DU_LIEU_DAU_VAO`).

---

## 5. Bảng mã lỗi chuẩn `THROW` (`>= 50001`) & Ánh xạ HTTP Status

### 5.1. Quy ước định dạng thông điệp lỗi T-SQL & bắt lỗi ở ExpressJS
- Mọi câu lệnh `THROW` trong SP tuân theo định dạng thống nhất:
  `THROW <error_number>, N'[<ERR_CODE>] <Mô tả ngắn gọn bằng tiếng Việt>', 1;`
- ExpressJS (`mssql`/tedious) đọc trực tiếp **`err.number`** trong error middleware để ánh xạ HTTP Status và trả JSON chuẩn `{ code, message, sqlErrorNumber }` cho ReactJS.

### 5.2. Danh mục 15 mã lỗi chuẩn

| Số lỗi (`err.number`) | Mã lỗi (`ERR_CODE`) | Ý nghĩa & điều kiện phát sinh | SP áp dụng | HTTP Status gợi ý |
|---:|---|---|---|---:|
| `50001` | `ERR_GHE_DA_GIU` | Ghế đã bị giữ/bán trên ít nhất 1 đoạn giao nhau (gồm cả trường hợp `CATCH` bắt SQL `2601`/`2627` trên `giu_cho_doan`). | `sp_tao_giu_cho`, `sp_doi_ve` | `409 Conflict` |
| `50002` | `ERR_HET_HAN_TTL` | Đơn đặt vé quá hạn giữ chỗ TTL (đã `COMMIT` chuyển đơn & toàn bộ vé sang `HET_HAN` và giải phóng đoạn ghế). | `sp_xac_nhan_thanh_toan` | `409 Conflict` |
| `50003` | `ERR_QUA_HAN_HOAN_4H` | Thời điểm yêu cầu hoàn/đổi còn `< 4` giờ trước `gio_di` tại ga đi (hoặc tàu đã chạy). | `sp_hoan_ve`, `sp_doi_ve` | `422 Unprocessable Entity` |
| `50004` | `ERR_TRUNG_REQUEST_KEY` | `request_key` đã được sử dụng thành công cho một đơn đặt vé **khác**. | `sp_xac_nhan_thanh_toan` | `409 Conflict` |
| `50005` | `ERR_VE_DA_SOAT` | Vé đã ở trạng thái `DA_SOAT` (không cho soát lại, không cho hoàn/đổi). | `sp_soat_ve`, `sp_hoan_ve`, `sp_doi_ve` | `409 Conflict` |
| `50006` | `ERR_VI_PHAM_TRE_EM_BR09` | Vi phạm quy tắc trẻ em `< 6` tuổi phải có người lớn đi kèm: đặt trẻ em không có người lớn; hoàn người lớn trước trẻ em; đổi người lớn sang chuyến khác khi còn trẻ em ở chuyến cũ. | `sp_tao_giu_cho`, `sp_hoan_ve`, `sp_doi_ve` | `422 Unprocessable Entity` |
| `50007` | `ERR_GHE_BAO_TRI` | Chỗ ngồi hoặc toa xe đang ở trạng thái `BAO_TRI`. | `sp_tao_giu_cho`, `sp_doi_ve` | `409 Conflict` |
| `50008` | `ERR_KHONG_TIM_THAY` | Không tìm thấy đối tượng (chuyến tàu, đơn đặt vé, vé, chỗ ngồi không thuộc chuyến, đối tượng khách, nhân viên, ga). | Tất cả SP | `404 Not Found` |
| `50009` | `ERR_TRANG_THAI_KHONG_HOP_LE` | Thực thể không ở trạng thái cho phép thực hiện nghiệp vụ (ví dụ chuyến không `MO_BAN`, đơn không `GIU_CHO`, vé không `DA_XUAT`). | `sp_tao_giu_cho`, `sp_xac_nhan_thanh_toan`, `sp_hoan_ve`, `sp_doi_ve`, `sp_soat_ve` | `409 Conflict` |
| `50010` | `ERR_CHANG_KHONG_HOP_LE` | `ga_di_id` hoặc `ga_den_id` không thuộc `lich_trinh_ga` của chuyến, hoặc `thu_tu_ga_di >= thu_tu_ga_den`. | `sp_tim_cho_trong`, `sp_tao_giu_cho`, `sp_doi_ve` | `400 Bad Request` |
| `50011` | `ERR_KHONG_CO_BANG_GIA` | Không tìm thấy `phien_ban_gia` đang `HOAT_DONG` phủ `ngay_khoi_hanh` cho `(tuyen_id, hang_cho_id)`. | `sp_tao_giu_cho`, `sp_doi_ve` | `422 Unprocessable Entity` |
| `50012` | `ERR_DU_LIEU_DAU_VAO` | Dữ liệu đầu vào không hợp lệ: JSON lỗi/rỗng, trùng ghế trong cùng đơn, sai định dạng SĐT/giấy tờ, truyền thiếu cả `@ve_id` & `@ma_ve`, cố đổi trực tiếp vé `TRE_EM_DUOI_6`, tiền âm. | Tất cả SP | `400 Bad Request` |
| `50013` | `ERR_SO_TIEN_KHONG_KHOP` | `@so_tien` thanh toán không khớp với `don_dat_ve.tong_tien`. | `sp_xac_nhan_thanh_toan` | `422 Unprocessable Entity` |
| `50020` | `ERR_CA_DA_MO` | *(Dự phòng Phần 4)* Nhân viên đã có 1 ca bán vé ở trạng thái `DANG_MO`. | `sp_mo_ca` | `409 Conflict` |
| `50021` | `ERR_CA_KHONG_HOP_LE` | *(Dự phòng Phần 4 & dùng tại Phần 3)* Thiếu `@ca_ban_ve_id` khi bán `TAI_QUAY`, hoặc ca không tồn tại / đã `DA_DONG`. | `sp_tao_giu_cho`, `sp_xac_nhan_thanh_toan`, `sp_hoan_ve`, `sp_doi_ve`, `sp_dong_ca` | `422 Unprocessable Entity` |

> **Lưu ý cho Backend ExpressJS:** Các lỗi hệ thống khác ngoài dải `50001–50099` (mất kết nối, timeout, lỗi ràng buộc không lường trước) ánh xạ về `500 Internal Server Error` và ghi log server để truy vết.
