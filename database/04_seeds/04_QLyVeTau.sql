-- ============================================================================
-- FILE: 04_seeds/01_seed_data.sql
-- Thứ tự chạy: 00 (tạo database) -> 01 (tạo bảng) -> trigger -> file này.
-- Chỉ chạy 1 lần trên database chưa có dữ liệu.
-- Kết quả: 150 vé + 15.000 dòng dữ liệu hiệu năng trên 8 bảng.
--   PHẦN 1: dữ liệu gốc (10 vé)
--   PHẦN 2: thêm 140 vé
--   PHẦN 3: 15.000 dòng hiệu năng
-- ============================================================================
USE quan_ly_ve_tau_hoa;
GO
SET QUOTED_IDENTIFIER ON;  -- bắt buộc vì có filtered index
SET NOCOUNT ON;            -- không in "1 row affected"
SET XACT_ABORT ON;         -- gặp lỗi thì hủy cả giao dịch

BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (SELECT 1 FROM dbo.tinh_tp)
        THROW 51000, N'Database đã có dữ liệu, không nạp lại.', 1;

    -- ===================== PHẦN 1: DỮ LIỆU GỐC =====================
    -- Mốc thời gian động (+07:00): các chuyến khởi hành sau hiện tại 3–5 ngày (tránh quá hạn hoàn/đổi)
    DECLARE @now      DATETIMEOFFSET(0) = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');
    DECLARE @ngay_se1 DATE = CAST(DATEADD(DAY, 3, @now) AS DATE);
    DECLARE @ngay_se2 DATE = CAST(DATEADD(DAY, 4, @now) AS DATE);
    DECLARE @ngay_na1 DATE = CAST(DATEADD(DAY, 5, @now) AS DATE);

    DECLARE @gio_se1 DATETIMEOFFSET(0) = TODATETIMEOFFSET(DATEADD(MINUTE, 19 * 60 + 30, CAST(@ngay_se1 AS DATETIME2(0))), '+07:00');
    DECLARE @gio_se2 DATETIMEOFFSET(0) = TODATETIMEOFFSET(DATEADD(MINUTE, 20 * 60 + 30, CAST(@ngay_se2 AS DATETIME2(0))), '+07:00');
    DECLARE @gio_na1 DATETIMEOFFSET(0) = TODATETIMEOFFSET(DATEADD(MINUTE, 21 * 60 + 50, CAST(@ngay_na1 AS DATETIME2(0))), '+07:00');

    DECLARE @gia_tu  DATE = DATEFROMPARTS(YEAR(@now), 1, 1);
    DECLARE @gia_den DATE = DATEFROMPARTS(YEAR(@now) + 2, 1, 1);

    -- 1. 10 tỉnh/thành & 10 ga chuẩn Bắc – Nam
    INSERT INTO dbo.tinh_tp (ma_tinh, ten_tinh) VALUES
        ('HN', N'TP. Hà Nội'),      ('NB',  N'Tỉnh Ninh Bình'),  ('TH',  N'Tỉnh Thanh Hóa'),
        ('NA', N'Tỉnh Nghệ An'),    ('QT',  N'Tỉnh Quảng Trị'),  ('HUE', N'TP. Huế'),
        ('DN', N'TP. Đà Nẵng'),     ('GL',  N'Tỉnh Gia Lai'),    ('KH',  N'Tỉnh Khánh Hòa'),
        ('HCM', N'TP. Hồ Chí Minh');

    INSERT INTO dbo.ga_tau (ma_ga, ten_ga, tinh_tp_id, dia_chi)
    SELECT v.ma_ga, v.ten_ga, t.id, v.dia_chi
    FROM (VALUES
        ('HN', N'Ga Hà Nội',    'HN',  N'120 Lê Duẩn, TP. Hà Nội'),
        ('ND', N'Ga Nam Định',  'NB',  N'02 Trần Đăng Ninh, Tỉnh Ninh Bình'),
        ('TH', N'Ga Thanh Hóa', 'TH',  N'19 Dương Đình Nghệ, Tỉnh Thanh Hóa'),
        ('VI', N'Ga Vinh',      'NA',  N'01 Lệ Ninh, Tỉnh Nghệ An'),
        ('DH', N'Ga Đồng Hới',  'QT',  N'Tiểu khu 4, Nam Lý, Tỉnh Quảng Trị'),
        ('HU', N'Ga Huế',       'HUE', N'02 Bùi Thị Xuân, TP. Huế'),
        ('DN', N'Ga Đà Nẵng',   'DN',  N'791 Hải Phòng, TP. Đà Nẵng'),
        ('DT', N'Ga Diêu Trì',  'GL',  N'Thị trấn Diêu Trì, Tỉnh Gia Lai'),
        ('NT', N'Ga Nha Trang', 'KH',  N'17 Thái Nguyên, Tỉnh Khánh Hòa'),
        ('SG', N'Ga Sài Gòn',   'HCM', N'01 Nguyễn Thông, TP. Hồ Chí Minh')
    ) v(ma_ga, ten_ga, ma_tinh, dia_chi)
    JOIN dbo.tinh_tp t ON t.ma_tinh = v.ma_tinh;

    -- 2. 03 tuyến đường sắt (BN_NAM 10 ga, BN_BAC 10 ga, HN_VI 4 ga) & lộ trình
    INSERT INTO dbo.tuyen_duong_sat (ma_tuyen, ten_tuyen, ga_dau_id, ga_cuoi_id, tong_km)
    SELECT v.ma, v.ten, gd.id, gc.id, v.km
    FROM (VALUES
        ('BN_NAM', N'Tuyến Bắc – Nam (Hà Nội → Sài Gòn)', 'HN', 'SG', 1726),
        ('BN_BAC', N'Tuyến Nam – Bắc (Sài Gòn → Hà Nội)', 'SG', 'HN', 1726),
        ('HN_VI',  N'Tuyến Khu Đoạn (Hà Nội → Vinh)',     'HN', 'VI',  319)
    ) v(ma, ten, g_dau, g_cuoi, km)
    JOIN dbo.ga_tau gd ON gd.ma_ga = v.g_dau
    JOIN dbo.ga_tau gc ON gc.ma_ga = v.g_cuoi;

    INSERT INTO dbo.lo_trinh_tuyen (tuyen_id, thu_tu_dung, ga_id, km_tich_luy, phut_tu_ga_dau)
    SELECT td.id, v.tt, g.id, v.km, v.phut
    FROM (VALUES
        -- BN_NAM (1..10)
        ('BN_NAM', 1, 'HN', 0, 0),       ('BN_NAM', 2, 'ND', 87, 110),    ('BN_NAM', 3, 'TH', 175, 215),
        ('BN_NAM', 4, 'VI', 319, 360),   ('BN_NAM', 5, 'DH', 522, 585),   ('BN_NAM', 6, 'HU', 688, 770),
        ('BN_NAM', 7, 'DN', 791, 920),   ('BN_NAM', 8, 'DT', 1096, 1280), ('BN_NAM', 9, 'NT', 1315, 1540),
        ('BN_NAM', 10, 'SG', 1726, 2040),
        -- BN_BAC (1..10 chiều ngược, km & phút tăng dần từ SG)
        ('BN_BAC', 1, 'SG', 0, 0),       ('BN_BAC', 2, 'NT', 411, 500),   ('BN_BAC', 3, 'DT', 630, 760),
        ('BN_BAC', 4, 'DN', 935, 1120),  ('BN_BAC', 5, 'HU', 1038, 1270), ('BN_BAC', 6, 'DH', 1204, 1455),
        ('BN_BAC', 7, 'VI', 1407, 1680), ('BN_BAC', 8, 'TH', 1551, 1825), ('BN_BAC', 9, 'ND', 1639, 1930),
        ('BN_BAC', 10, 'HN', 1726, 2040),
        -- HN_VI (4 ga kiểm chứng N ga động)
        ('HN_VI', 1, 'HN', 0, 0),        ('HN_VI', 2, 'ND', 87, 110),
        ('HN_VI', 3, 'TH', 175, 215),    ('HN_VI', 4, 'VI', 319, 360)
    ) v(ma_tuyen, tt, ma_ga, km, phut)
    JOIN dbo.tuyen_duong_sat td ON td.ma_tuyen = v.ma_tuyen
    JOIN dbo.ga_tau g           ON g.ma_ga     = v.ma_ga;

    -- 3. 03 hạng toa, 03 toa xe & 18 chỗ ngồi mẫu (06 chỗ/toa; có tang_giuong NULL & 01 ghế BAO_TRI)
    INSERT INTO dbo.hang_cho (ma_hang, ten_hang, mo_ta, so_cho_mac_dinh) VALUES
        ('NMDH', N'Ngồi mềm điều hòa',   N'Ghế ngồi mềm, không phân tầng',              64),
        ('BnL',  N'Giường khoang 6 BnL', N'3 tầng hệ số 1.15 / 1.00 / 0.90',            42),
        ('AnL',  N'Giường khoang 4 VIP', N'2 tầng hệ số 1.10 / 1.00',                   28);

    INSERT INTO dbo.toa_xe (ma_toa, hang_cho_id, ten_toa)
    SELECT v.ma_toa, h.id, v.ten_toa
    FROM (VALUES
        ('TOA-NMDH-01', 'NMDH', N'Toa 1 - Ngồi mềm điều hòa'),
        ('TOA-BnL-01',  'BnL',  N'Toa 2 - Giường khoang 6'),
        ('TOA-AnL-01',  'AnL',  N'Toa 3 - Giường khoang 4 VIP')
    ) v(ma_toa, ma_hang, ten_toa)
    JOIN dbo.hang_cho h ON h.ma_hang = v.ma_hang;

    INSERT INTO dbo.cho_ngoi (toa_xe_id, so_cho, so_khoang, tang_giuong, he_so_tang, trang_thai)
    SELECT t.id, v.so_cho, v.khoang, v.tang, v.hs, v.tt
    FROM (VALUES
        -- NMDH: 6 ghế (tang_giuong NULL, ghế 06 đang BAO_TRI)
        ('TOA-NMDH-01', '01', NULL, NULL, 1.00, 'HOAT_DONG'),
        ('TOA-NMDH-01', '02', NULL, NULL, 1.00, 'HOAT_DONG'),
        ('TOA-NMDH-01', '03', NULL, NULL, 1.00, 'HOAT_DONG'),
        ('TOA-NMDH-01', '04', NULL, NULL, 1.00, 'HOAT_DONG'),
        ('TOA-NMDH-01', '05', NULL, NULL, 1.00, 'HOAT_DONG'),
        ('TOA-NMDH-01', '06', NULL, NULL, 1.00, 'BAO_TRI'),
        -- BnL: 6 giường đủ 3 tầng (1.15 / 1.00 / 0.90)
        ('TOA-BnL-01',  '01', 1, 1, 1.15, 'HOAT_DONG'),
        ('TOA-BnL-01',  '02', 1, 1, 1.15, 'HOAT_DONG'),
        ('TOA-BnL-01',  '03', 1, 2, 1.00, 'HOAT_DONG'),
        ('TOA-BnL-01',  '04', 1, 2, 1.00, 'HOAT_DONG'),
        ('TOA-BnL-01',  '05', 1, 3, 0.90, 'HOAT_DONG'),
        ('TOA-BnL-01',  '06', 1, 3, 0.90, 'HOAT_DONG'),
        -- AnL: 6 giường đủ 2 tầng (1.10 / 1.00)
        ('TOA-AnL-01',  '01', 1, 1, 1.10, 'HOAT_DONG'),
        ('TOA-AnL-01',  '02', 1, 1, 1.10, 'HOAT_DONG'),
        ('TOA-AnL-01',  '03', 1, 2, 1.00, 'HOAT_DONG'),
        ('TOA-AnL-01',  '04', 1, 2, 1.00, 'HOAT_DONG'),
        ('TOA-AnL-01',  '05', 2, 1, 1.10, 'HOAT_DONG'),
        ('TOA-AnL-01',  '06', 2, 2, 1.00, 'HOAT_DONG')
    ) v(ma_toa, so_cho, khoang, tang, hs, tt)
    JOIN dbo.toa_xe t ON t.ma_toa = v.ma_toa;

    -- 4. 06 đối tượng khách & 09 phiên bản giá đang hiệu lực (BN_NAM + BnL = 1.100đ/km -> khớp 901.000đ)
    INSERT INTO dbo.doi_tuong_khach (ma_doi_tuong, ten_doi_tuong, ty_le_giam, chiem_cho) VALUES
        ('NGUOI_LON',      N'Người lớn',                  0.00, 1),
        ('SINH_VIEN',      N'Sinh viên',                 10.00, 1),
        ('NGUOI_CAO_TUOI', N'Người cao tuổi (từ 60)',    15.00, 1),
        ('TRE_EM_6_10',    N'Trẻ em từ 6 đến 10 tuổi',   25.00, 1),
        ('TRE_EM_DUOI_6',  N'Trẻ em dưới 6 tuổi',       100.00, 0),
        ('THUONG_BINH',    N'Thương binh / Chính sách',  30.00, 1);

    INSERT INTO dbo.phien_ban_gia (tuyen_id, hang_cho_id, don_gia_km, tu_ngay, den_ngay)
    SELECT td.id, hc.id, v.gia, @gia_tu, @gia_den
    FROM dbo.tuyen_duong_sat td
    CROSS JOIN (VALUES ('NMDH', 800), ('BnL', 1100), ('AnL', 1400)) v(ma_hang, gia)
    JOIN dbo.hang_cho hc ON hc.ma_hang = v.ma_hang;

    -- 5. 06 người dùng (A01–A04, tên phổ thông, có email NULL) & 01 ca bán vé DANG_MO
    INSERT INTO dbo.nguoi_dung (ten_dang_nhap, mat_khau_hash, ho_ten, sdt, email, vai_tro, ga_cong_tac_id)
    SELECT v.tdn, v.mk, v.ten, v.sdt, v.email, v.vt, g.id
    FROM (VALUES
        ('admin_01',    N'$2b$10$demoHashAdmin01',  N'Nguyễn Văn An',    '0901000001', N'admin@dsvn-demo.vn',   'A01', NULL),
        ('dieudo_01',   N'$2b$10$demoHashDieuDo01', N'Trần Thị Bình',    '0901000002', NULL,                    'A02', NULL),
        ('nv_banve_hn', N'$2b$10$demoHashNvHn01',   N'Lê Minh Tuấn',     '0901000003', N'tuan.hn@dsvn-demo.vn', 'A03', 'HN'),
        ('nv_banve_sg', N'$2b$10$demoHashNvSg01',   N'Phạm Ngọc Hân',    '0901000004', N'han.sg@dsvn-demo.vn',  'A03', 'SG'),
        ('khach_01',    N'$2b$10$demoHashKhach01',  N'Nguyễn Minh Đức',  '0912345678', N'duc.sv@demo.edu.vn',   'A04', NULL),
        ('khach_02',    N'$2b$10$demoHashKhach02',  N'Hoàng Thị Mai Anh','0987654321', N'maianh@demo.vn',       'A04', NULL)
    ) v(tdn, mk, ten, sdt, email, vt, ma_ga)
    LEFT JOIN dbo.ga_tau g ON g.ma_ga = v.ma_ga;

    INSERT INTO dbo.ca_ban_ve (nhan_vien_id, ga_id, mo_ca_luc, tien_dau_ca)
    SELECT nd.id, g.id, DATEADD(HOUR, -2, @now), 5000000
    FROM dbo.nguoi_dung nd
    JOIN dbo.ga_tau g ON g.ma_ga = 'HN'
    WHERE nd.ten_dang_nhap = 'nv_banve_hn';

    -- 6. 03 chuyến tàu: tạo CHUA_MO_BAN -> ghép toa & sinh lich_trinh_ga (ga giữa dừng 5 phút) -> chuyển MO_BAN (BR06)
    INSERT INTO dbo.chuyen_tau (mac_tau, tuyen_id, ngay_khoi_hanh, gio_khoi_hanh, trang_thai)
    SELECT v.mac, td.id, v.ngay, v.gio, 'CHUA_MO_BAN'
    FROM (VALUES
        ('SE1', 'BN_NAM', @ngay_se1, @gio_se1),
        ('SE2', 'BN_BAC', @ngay_se2, @gio_se2),
        ('NA1', 'HN_VI',  @ngay_na1, @gio_na1)
    ) v(mac, ma_tuyen, ngay, gio)
    JOIN dbo.tuyen_duong_sat td ON td.ma_tuyen = v.ma_tuyen;

    INSERT INTO dbo.chuyen_tau_toa_xe (chuyen_tau_id, toa_xe_id, so_thu_tu_toa)
    SELECT ct.id, tx.id,
           CASE tx.ma_toa WHEN 'TOA-NMDH-01' THEN 1 WHEN 'TOA-BnL-01' THEN 2 ELSE 3 END
    FROM dbo.chuyen_tau ct
    CROSS JOIN dbo.toa_xe tx;

    -- Giờ đến / giờ đi = giờ khởi hành + số phút từ ga đầu (ga giữa dừng 5 phút)
    INSERT INTO dbo.lich_trinh_ga (chuyen_tau_id, thu_tu_dung, ga_id, km_tich_luy, gio_den, gio_di)
    SELECT ct.id, l.thu_tu_dung, l.ga_id, l.km_tich_luy,
           CASE WHEN l.thu_tu_dung = 1 THEN NULL
                ELSE DATEADD(MINUTE, l.phut_tu_ga_dau, ct.gio_khoi_hanh) END,
           CASE WHEN l.ga_id = t.ga_cuoi_id THEN NULL
                WHEN l.thu_tu_dung = 1 THEN ct.gio_khoi_hanh
                ELSE DATEADD(MINUTE, l.phut_tu_ga_dau + 5, ct.gio_khoi_hanh) END
    FROM dbo.chuyen_tau ct
    JOIN dbo.tuyen_duong_sat t ON t.id = ct.tuyen_id
    JOIN dbo.lo_trinh_tuyen l  ON l.tuyen_id = ct.tuyen_id;

    -- Sau khi lịch trình đã đầy đủ mới mở bán (trigger BR06 khóa lich_trinh_ga từ lúc này)
    UPDATE dbo.chuyen_tau SET trang_thai = 'MO_BAN';

    -- 7. 07 đơn đặt vé, 10 vé mẫu (Snapshot BR08), 34 dòng giu_cho_doan, 06 thanh_toan (gồm 01 HOAN_TIEN), 01 hoàn vé & 01 audit JSON
    DECLARE @kh1 BIGINT = (SELECT id FROM dbo.nguoi_dung WHERE ten_dang_nhap = 'khach_01');
    DECLARE @kh2 BIGINT = (SELECT id FROM dbo.nguoi_dung WHERE ten_dang_nhap = 'khach_02');
    DECLARE @nv1 BIGINT = (SELECT id FROM dbo.nguoi_dung WHERE ten_dang_nhap = 'nv_banve_hn');
    DECLARE @ca1 BIGINT = (SELECT id FROM dbo.ca_ban_ve  WHERE nhan_vien_id = @nv1 AND trang_thai = 'DANG_MO');

    DECLARE @se1 BIGINT = (SELECT id FROM dbo.chuyen_tau WHERE mac_tau = 'SE1');
    DECLARE @se2 BIGINT = (SELECT id FROM dbo.chuyen_tau WHERE mac_tau = 'SE2');
    DECLARE @na1 BIGINT = (SELECT id FROM dbo.chuyen_tau WHERE mac_tau = 'NA1');

    DECLARE @g_hn BIGINT = (SELECT id FROM dbo.ga_tau WHERE ma_ga = 'HN');
    DECLARE @g_vi BIGINT = (SELECT id FROM dbo.ga_tau WHERE ma_ga = 'VI');
    DECLARE @g_hu BIGINT = (SELECT id FROM dbo.ga_tau WHERE ma_ga = 'HU');
    DECLARE @g_dn BIGINT = (SELECT id FROM dbo.ga_tau WHERE ma_ga = 'DN');
    DECLARE @g_sg BIGINT = (SELECT id FROM dbo.ga_tau WHERE ma_ga = 'SG');

    DECLARE @dt_nl  BIGINT = (SELECT id FROM dbo.doi_tuong_khach WHERE ma_doi_tuong = 'NGUOI_LON');
    DECLARE @dt_sv  BIGINT = (SELECT id FROM dbo.doi_tuong_khach WHERE ma_doi_tuong = 'SINH_VIEN');
    DECLARE @dt_nct BIGINT = (SELECT id FROM dbo.doi_tuong_khach WHERE ma_doi_tuong = 'NGUOI_CAO_TUOI');
    DECLARE @dt_te6 BIGINT = (SELECT id FROM dbo.doi_tuong_khach WHERE ma_doi_tuong = 'TRE_EM_6_10');
    DECLARE @dt_te0 BIGINT = (SELECT id FROM dbo.doi_tuong_khach WHERE ma_doi_tuong = 'TRE_EM_DUOI_6');
    DECLARE @dt_tb  BIGINT = (SELECT id FROM dbo.doi_tuong_khach WHERE ma_doi_tuong = 'THUONG_BINH');

    DECLARE @c_bnl1  BIGINT = (SELECT c.id FROM dbo.cho_ngoi c JOIN dbo.toa_xe t ON t.id = c.toa_xe_id WHERE t.ma_toa = 'TOA-BnL-01'  AND c.so_cho = '01');
    DECLARE @c_bnl3  BIGINT = (SELECT c.id FROM dbo.cho_ngoi c JOIN dbo.toa_xe t ON t.id = c.toa_xe_id WHERE t.ma_toa = 'TOA-BnL-01'  AND c.so_cho = '03');
    DECLARE @c_anl1  BIGINT = (SELECT c.id FROM dbo.cho_ngoi c JOIN dbo.toa_xe t ON t.id = c.toa_xe_id WHERE t.ma_toa = 'TOA-AnL-01'  AND c.so_cho = '01');
    DECLARE @c_anl3  BIGINT = (SELECT c.id FROM dbo.cho_ngoi c JOIN dbo.toa_xe t ON t.id = c.toa_xe_id WHERE t.ma_toa = 'TOA-AnL-01'  AND c.so_cho = '03');
    DECLARE @c_nmdh1 BIGINT = (SELECT c.id FROM dbo.cho_ngoi c JOIN dbo.toa_xe t ON t.id = c.toa_xe_id WHERE t.ma_toa = 'TOA-NMDH-01' AND c.so_cho = '01');
    DECLARE @c_nmdh2 BIGINT = (SELECT c.id FROM dbo.cho_ngoi c JOIN dbo.toa_xe t ON t.id = c.toa_xe_id WHERE t.ma_toa = 'TOA-NMDH-01' AND c.so_cho = '02');
    DECLARE @c_nmdh3 BIGINT = (SELECT c.id FROM dbo.cho_ngoi c JOIN dbo.toa_xe t ON t.id = c.toa_xe_id WHERE t.ma_toa = 'TOA-NMDH-01' AND c.so_cho = '03');

    DECLARE @p_nam_nm BIGINT = (SELECT p.id FROM dbo.phien_ban_gia p JOIN dbo.tuyen_duong_sat t ON t.id = p.tuyen_id JOIN dbo.hang_cho h ON h.id = p.hang_cho_id WHERE t.ma_tuyen = 'BN_NAM' AND h.ma_hang = 'NMDH');
    DECLARE @p_nam_bl BIGINT = (SELECT p.id FROM dbo.phien_ban_gia p JOIN dbo.tuyen_duong_sat t ON t.id = p.tuyen_id JOIN dbo.hang_cho h ON h.id = p.hang_cho_id WHERE t.ma_tuyen = 'BN_NAM' AND h.ma_hang = 'BnL');
    DECLARE @p_nam_al BIGINT = (SELECT p.id FROM dbo.phien_ban_gia p JOIN dbo.tuyen_duong_sat t ON t.id = p.tuyen_id JOIN dbo.hang_cho h ON h.id = p.hang_cho_id WHERE t.ma_tuyen = 'BN_NAM' AND h.ma_hang = 'AnL');
    DECLARE @p_bac_bl BIGINT = (SELECT p.id FROM dbo.phien_ban_gia p JOIN dbo.tuyen_duong_sat t ON t.id = p.tuyen_id JOIN dbo.hang_cho h ON h.id = p.hang_cho_id WHERE t.ma_tuyen = 'BN_BAC' AND h.ma_hang = 'BnL');
    DECLARE @p_bac_al BIGINT = (SELECT p.id FROM dbo.phien_ban_gia p JOIN dbo.tuyen_duong_sat t ON t.id = p.tuyen_id JOIN dbo.hang_cho h ON h.id = p.hang_cho_id WHERE t.ma_tuyen = 'BN_BAC' AND h.ma_hang = 'AnL');
    DECLARE @p_vi_nm  BIGINT = (SELECT p.id FROM dbo.phien_ban_gia p JOIN dbo.tuyen_duong_sat t ON t.id = p.tuyen_id JOIN dbo.hang_cho h ON h.id = p.hang_cho_id WHERE t.ma_tuyen = 'HN_VI'  AND h.ma_hang = 'NMDH');

    -- BR04: TTL giữ chỗ = 10 phút (het_han_luc = tao_luc + 10 phút). ONLINE có nguoi_dat_id; TAI_QUAY có ca_ban_ve_id.
    INSERT INTO dbo.don_dat_ve (ma_don, nguoi_dat_id, ca_ban_ve_id, ho_ten_nguoi_dat, sdt_lien_he, email, kenh_ban, tong_tien, het_han_luc, trang_thai, tao_luc) VALUES
        ('DDV-SE1-001', @kh1, NULL, N'Nguyễn Minh Đức',   '0912345678', N'duc.sv@demo.edu.vn',  'ONLINE',    901000, DATEADD(MINUTE, -50, @now), 'DA_THANH_TOAN', DATEADD(MINUTE, -60, @now)),
        ('DDV-SE1-002', NULL, @ca1, N'Trần Quốc Bảo',     '0911223344', N'bao.tran@demo.vn',    'TAI_QUAY', 1183000, DATEADD(MINUTE, -40, @now), 'DA_THANH_TOAN', DATEADD(MINUTE, -50, @now)),
        ('DDV-SE1-003', @kh2, NULL, N'Hoàng Thị Mai Anh', '0987654321', N'maianh@demo.vn',      'ONLINE',   2658000, DATEADD(MINUTE, -30, @now), 'DA_THANH_TOAN', DATEADD(MINUTE, -40, @now)),
        ('DDV-NA1-004', NULL, @ca1, N'Phạm Văn Hòa',      '0933445566', NULL,                   'TAI_QUAY',  217000, DATEADD(MINUTE, -60, @now), 'DA_THANH_TOAN', DATEADD(MINUTE, -70, @now)),
        ('DDV-SE1-005', @kh1, NULL, N'Đỗ Minh Quân',      '0944556677', N'quan.do@demo.vn',     'ONLINE',    963000, DATEADD(MINUTE,   5, @now), 'GIU_CHO',       DATEADD(MINUTE,  -5, @now)),
        ('DDV-SE2-006', @kh2, NULL, N'Vũ Thu Trang',      '0955667788', N'trang.vu@demo.vn',    'ONLINE',   1029000, DATEADD(MINUTE, -20, @now), 'GIU_CHO',       DATEADD(MINUTE, -30, @now)),
        ('DDV-SE2-007', NULL, @ca1, N'Ngô Đức Thắng',     '0966778899', N'thang.ngo@demo.vn',   'TAI_QUAY', 1691000, DATEADD(MINUTE, -85, @now), 'DA_THANH_TOAN', DATEADD(MINUTE, -95, @now));

    DECLARE @d1 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-SE1-001');
    DECLARE @d2 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-SE1-002');
    DECLARE @d3 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-SE1-003');
    DECLARE @d4 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-NA1-004');
    DECLARE @d5 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-SE1-005');
    DECLARE @d6 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-SE2-006');
    DECLARE @d7 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-SE2-007');

    -- BR08: gia_goc = giá thô (km * đơn giá * hệ số tầng); so_tien_giam = ROUND(gia_goc * ty_le_giam, 0);
    --       gia_ve = làm tròn 1 lần đến hàng nghìn của (gia_goc - so_tien_giam)  (ràng buộc ck_ve_gia_lam_tron)
    INSERT INTO dbo.ve (
        ma_ve, don_dat_ve_id, chuyen_tau_id, cho_ngoi_id, ga_di_id, ga_den_id, thu_tu_ga_di, thu_tu_ga_den,
        phien_ban_gia_id, doi_tuong_id, ho_ten_hk, loai_giay_to, so_giay_to, ngay_sinh_hk,
        gia_goc, so_tien_giam, gia_ve, trang_thai, soat_ve_luc
    ) VALUES
        -- Nối chặng 1: 791km * 1100 * 1.15 = 1,000,615; giảm 10% = 100,062 -> 900,553 -> làm tròn 901,000
        ('VE-SE1-001', @d1, @se1, @c_bnl1,  @g_hn, @g_dn, 1,  7, @p_nam_bl, @dt_sv,  N'Nguyễn Minh Đức',   'THE_SV',         'SV20250001',   '2005-05-15', 1000615,  100062,  901000, 'DA_XUAT', NULL),
        -- Nối chặng 2 trên CÙNG giường BnL #01 (đoạn 7..9 không đè 1..6): 935km * 1100 * 1.15 = 1,182,775 -> 1,183,000
        ('VE-SE1-002', @d2, @se1, @c_bnl1,  @g_dn, @g_sg, 7, 10, @p_nam_bl, @dt_nl,  N'Trần Quốc Bảo',     'CCCD',           '048092001234', '1992-08-20', 1182775,       0, 1183000, 'DA_XUAT', NULL),
        -- Đơn gia đình: 1 Người lớn + 1 Trẻ em < 6 (BR09: cho_ngoi_id NULL, không chèn giu_cho_doan; giảm 100% trên giá thô)
        ('VE-SE1-003', @d3, @se1, @c_anl1,  @g_hn, @g_sg, 1, 10, @p_nam_al, @dt_nl,  N'Hoàng Thị Mai Anh', 'CCCD',           '001194005678', '1994-03-12', 2658040,       0, 2658000, 'DA_XUAT', NULL),
        ('VE-SE1-004', @d3, @se1, NULL,     @g_hn, @g_sg, 1, 10, @p_nam_al, @dt_te0, N'Hoàng Gia Bảo',     'GIAY_KHAI_SINH', 'KS-2023-0088', DATEADD(YEAR, -3, @ngay_se1), 2416400, 2416400,       0, 'DA_XUAT', NULL),
        -- Vé tuyến ngắn 4 ga NA1 (chưa soát vì tàu chạy sau 5 ngày): 319km * 800 = 255,200; giảm 15% = 38,280 -> 216,920 -> 217,000
        ('VE-NA1-005', @d4, @na1, @c_nmdh1, @g_hn, @g_vi, 1,  4, @p_vi_nm,  @dt_nct, N'Phạm Văn Hòa',      'CCCD',           '038058009911', '1958-11-05',  255200,   38280,  217000, 'DA_XUAT', NULL),
        -- 02 vé GIU_CHO còn hạn (TTL 10 phút, còn 5 phút) (BR04)
        ('VE-SE1-006', @d5, @se1, @c_nmdh2, @g_hn, @g_hu, 1,  6, @p_nam_nm, @dt_nl,  N'Đỗ Minh Quân',      'CCCD',           '001089004321', '1989-02-14',  550400,       0,  550000, 'GIU_CHO', NULL),
        ('VE-SE1-007', @d5, @se1, @c_nmdh3, @g_hn, @g_hu, 1,  6, @p_nam_nm, @dt_te6, N'Đỗ Bảo Ngọc',       'GIAY_KHAI_SINH', 'KS-2018-0192', DATEADD(YEAR, -8, @ngay_se1),  550400,  137600,  413000, 'GIU_CHO', NULL),
        -- 02 vé GIU_CHO đã quá hạn 20 phút (1 Người lớn + 1 Trẻ em < 6) để test Lazy Cleanup
        ('VE-SE2-008', @d6, @se2, @c_bnl3,  @g_sg, @g_dn, 1,  4, @p_bac_bl, @dt_nl,  N'Vũ Thu Trang',      'CCCD',           '079195007788', '1995-06-22', 1028500,       0, 1029000, 'GIU_CHO', NULL),
        ('VE-SE2-009', @d6, @se2, NULL,     @g_sg, @g_dn, 1,  4, @p_bac_bl, @dt_te0, N'Vũ Minh Khôi',      'GIAY_KHAI_SINH', 'KS-2024-0311', DATEADD(YEAR, -2, @ngay_se2), 1028500, 1028500,       0, 'GIU_CHO', NULL),
        -- 01 vé đã hoàn (DA_HUY, không còn khóa đoạn): 1726km * 1400 = 2,416,400; giảm 30% = 724,920 -> 1,691,480 -> 1,691,000
        ('VE-SE2-010', @d7, @se2, @c_anl3,  @g_sg, @g_hn, 1, 10, @p_bac_al, @dt_tb,  N'Ngô Đức Thắng',     'CCCD',           '030065003344', '1965-04-30', 2416400,  724920, 1691000, 'DA_HUY',  NULL);

    -- BR02: mỗi chặng ghế đi qua là 1 dòng khóa (bỏ trẻ dưới 6 tuổi và vé đã hủy)
    INSERT INTO dbo.giu_cho_doan (chuyen_tau_id, cho_ngoi_id, thu_tu_doan, ve_id, het_han_luc)
    SELECT v.chuyen_tau_id, v.cho_ngoi_id, l.thu_tu_dung, v.id,
           CASE WHEN v.trang_thai = 'GIU_CHO' THEN d.het_han_luc ELSE NULL END
    FROM dbo.ve v
    JOIN dbo.don_dat_ve d ON d.id = v.don_dat_ve_id
    JOIN dbo.lich_trinh_ga l ON l.chuyen_tau_id = v.chuyen_tau_id
                            AND l.thu_tu_dung >= v.thu_tu_ga_di
                            AND l.thu_tu_dung <  v.thu_tu_ga_den
    WHERE v.cho_ngoi_id IS NOT NULL
      AND v.trang_thai IN ('GIU_CHO', 'DA_XUAT');

    -- BR10: 06 chứng từ thanh toán phủ đủ 4 phương thức (TIEN_MAT, VIETQR, CHUYEN_KHOAN, THE_NGAN_HANG); đơn 007 có thêm dòng HOAN_TIEN
    INSERT INTO dbo.thanh_toan (don_dat_ve_id, ca_ban_ve_id, phuong_thuc, so_tien, request_key, trang_thai, thanh_toan_luc) VALUES
        (@d1, NULL, 'CHUYEN_KHOAN',   901000, 'REQ-SEED-001',    'THANH_CONG', DATEADD(MINUTE, -58, @now)),
        (@d2, @ca1, 'TIEN_MAT',      1183000, 'REQ-SEED-002',    'THANH_CONG', DATEADD(MINUTE, -48, @now)),
        (@d3, NULL, 'VIETQR',        2658000, 'REQ-SEED-003',    'THANH_CONG', DATEADD(MINUTE, -38, @now)),
        (@d4, @ca1, 'TIEN_MAT',       217000, 'REQ-SEED-004',    'THANH_CONG', DATEADD(MINUTE, -68, @now)),
        (@d7, @ca1, 'THE_NGAN_HANG', 1691000, 'REQ-SEED-007',    'THANH_CONG', DATEADD(MINUTE, -90, @now)),
        (@d7, @ca1, 'THE_NGAN_HANG', 1522000, 'REQ-SEED-007-RF', 'HOAN_TIEN',  DATEADD(MINUTE, -38, @now));

    -- BR13: 01 yêu cầu hoàn vé mẫu (đã duyệt) cho VE-SE2-010 (phạt 10% trước giờ tàu chạy > 24h)
    DECLARE @ve10 BIGINT = (SELECT id FROM dbo.ve WHERE ma_ve = 'VE-SE2-010');

    INSERT INTO dbo.yeu_cau_hoan_doi (
        ve_cu_id, ve_moi_id, nhan_vien_duyet_id, ca_ban_ve_id,
        loai_yeu_cau, trang_thai, ty_le_phi, phi_phat, tien_hoan_tra, tien_chenh_lech, ly_do, thuc_hien_luc
    ) VALUES (
        @ve10, NULL, @nv1, @ca1,
        'HOAN_VE', 'DA_DUYET', 10.00, 169000, 1522000, 0,
        N'Hành khách thay đổi lịch trình trước giờ tàu chạy > 24 giờ',
        DATEADD(MINUTE, -40, @now)
    );

    -- BR15: 01 dòng Audit Log mẫu cho yeu_cau_hoan_doi (INSERT, du_lieu_cu = NULL), ghi tay trong seed (file này chưa tạo trigger audit)
    DECLARE @ychd_id  BIGINT        = SCOPE_IDENTITY();
    DECLARE @json_moi NVARCHAR(MAX) = CONCAT(N'{"ve_cu_id":', @ve10, N',"trang_thai":"DA_DUYET"}');

    INSERT INTO dbo.lich_su_audit (nguoi_thuc_hien_id, ten_bang, ma_ban_ghi, hanh_dong, du_lieu_cu, du_lieu_moi, thoi_gian)
    VALUES (@nv1, 'yeu_cau_hoan_doi', CAST(@ychd_id AS NVARCHAR(100)), 'INSERT', NULL, @json_moi, DATEADD(MINUTE, -40, @now));

    -- ===================== PHẦN 2: THÊM 140 VÉ =====================
    -- 14 chuyến EX, mỗi chuyến 10 vé. Chuyến 1-3 đã chạy, chuyến 4-14 sắp chạy.
    DECLARE @t INT = 1, @i INT = 1;
    DECLARE @mac VARCHAR(20), @ngay DATE, @gio DATETIMEOFFSET(0);
    DECLARE @ct BIGINT, @tuyen BIGINT;

    WHILE @t <= 14
    BEGIN
        SET @mac = 'EX' + RIGHT('00' + CAST(@t AS VARCHAR(2)), 2);

        IF @t <= 3
            SET @ngay = DATEADD(DAY, -@t - 2, CAST(@now AS DATE));
        ELSE
            SET @ngay = DATEADD(DAY, @t + 6, CAST(@now AS DATE));

        SET @gio = TODATETIMEOFFSET(DATEADD(HOUR, 6, CAST(@ngay AS DATETIME2(0))), '+07:00');

        IF @t % 3 = 1      SELECT @tuyen = id FROM dbo.tuyen_duong_sat WHERE ma_tuyen = 'BN_NAM';
        ELSE IF @t % 3 = 2 SELECT @tuyen = id FROM dbo.tuyen_duong_sat WHERE ma_tuyen = 'BN_BAC';
        ELSE               SELECT @tuyen = id FROM dbo.tuyen_duong_sat WHERE ma_tuyen = 'HN_VI';

        -- Tạo chuyến (chưa mở bán)
        INSERT INTO dbo.chuyen_tau (mac_tau, tuyen_id, ngay_khoi_hanh, gio_khoi_hanh)
        VALUES (@mac, @tuyen, @ngay, @gio);
        SET @ct = SCOPE_IDENTITY();   -- id vừa được tạo

        -- Gắn 3 toa
        INSERT INTO dbo.chuyen_tau_toa_xe (chuyen_tau_id, toa_xe_id, so_thu_tu_toa)
        SELECT @ct, id, ROW_NUMBER() OVER (ORDER BY id)
        FROM dbo.toa_xe;

        -- Tạo lịch trình ga
        INSERT INTO dbo.lich_trinh_ga (chuyen_tau_id, thu_tu_dung, ga_id, km_tich_luy, gio_den, gio_di)
        SELECT @ct, l.thu_tu_dung, l.ga_id, l.km_tich_luy,
               CASE WHEN l.thu_tu_dung = 1 THEN NULL
                    ELSE DATEADD(MINUTE, l.phut_tu_ga_dau, @gio) END,
               CASE WHEN l.ga_id = t.ga_cuoi_id THEN NULL
                    WHEN l.thu_tu_dung = 1 THEN @gio
                    ELSE DATEADD(MINUTE, l.phut_tu_ga_dau + 5, @gio) END
        FROM dbo.lo_trinh_tuyen l
        JOIN dbo.tuyen_duong_sat t ON t.id = l.tuyen_id
        WHERE l.tuyen_id = @tuyen;

        -- Có lịch trình rồi mới đổi trạng thái (BR06)
        IF @t <= 3
            UPDATE dbo.chuyen_tau SET trang_thai = 'HOAN_THANH' WHERE id = @ct;
        ELSE
            UPDATE dbo.chuyen_tau SET trang_thai = 'MO_BAN' WHERE id = @ct;

        SET @t = @t + 1;
    END;

    -- Đánh số 17 ghế đang hoạt động: 1, 2, 3...
    SELECT ROW_NUMBER() OVER (ORDER BY id) AS stt, id
    INTO #ghe
    FROM dbo.cho_ngoi
    WHERE trang_thai = 'HOAT_DONG';

    DECLARE @cho BIGINT, @pbg BIGINT, @don BIGINT, @dt BIGINT, @nguoi BIGINT;
    DECLARE @so_ga INT, @di INT, @den INT, @km_di INT, @km_den INT;
    DECLARE @ga_di BIGINT, @ga_den BIGINT, @gio_len DATETIMEOFFSET(0), @tao DATETIMEOFFSET(0);
    DECLARE @don_gia DECIMAL(12,0), @he_so DECIMAL(4,2), @ty_le DECIMAL(5,2);
    DECLARE @gia_goc DECIMAL(18,0), @giam DECIMAL(18,0), @gia_ve DECIMAL(18,0);
    DECLARE @trang_thai VARCHAR(20), @pt VARCHAR(30), @so VARCHAR(5);

    WHILE @i <= 140
    BEGIN
        SET @so  = RIGHT('000' + CAST(@i AS VARCHAR(3)), 3);
        SET @mac = 'EX' + RIGHT('00' + CAST((@i - 1) / 10 + 1 AS VARCHAR(2)), 2);

        -- Chuyến và ghế (10 vé cùng chuyến ngồi 10 ghế khác nhau)
        SELECT @ct = id, @tuyen = tuyen_id, @gio = gio_khoi_hanh
        FROM dbo.chuyen_tau WHERE mac_tau = @mac;
        SELECT @cho = id FROM #ghe WHERE stt = (@i - 1) % 17 + 1;

        -- Chặng đi: cả tuyến, nửa đầu hoặc nửa sau
        SELECT @so_ga = COUNT(*) FROM dbo.lich_trinh_ga WHERE chuyen_tau_id = @ct;
        SET @di = 1;
        SET @den = @so_ga;
        IF @i % 3 = 1 SET @den = @so_ga / 2 + 1;
        IF @i % 3 = 2 SET @di  = @so_ga / 2;

        SELECT @ga_di = ga_id, @km_di = km_tich_luy, @gio_len = gio_di
        FROM dbo.lich_trinh_ga WHERE chuyen_tau_id = @ct AND thu_tu_dung = @di;
        SELECT @ga_den = ga_id, @km_den = km_tich_luy
        FROM dbo.lich_trinh_ga WHERE chuyen_tau_id = @ct AND thu_tu_dung = @den;

        -- Đối tượng khách: cứ 5 vé có 1 sinh viên
        SET @dt = @dt_nl;
        IF @i % 5 = 0 SET @dt = @dt_sv;
        SELECT @ty_le = ty_le_giam FROM dbo.doi_tuong_khach WHERE id = @dt;

        -- Giá = số km x đơn giá x hệ số tầng, trừ giảm giá, làm tròn nghìn
        SELECT @pbg = p.id, @don_gia = p.don_gia_km, @he_so = c.he_so_tang
        FROM dbo.cho_ngoi c
        JOIN dbo.toa_xe x ON x.id = c.toa_xe_id
        JOIN dbo.phien_ban_gia p ON p.hang_cho_id = x.hang_cho_id AND p.tuyen_id = @tuyen
        WHERE c.id = @cho;

        SET @gia_goc = ROUND((@km_den - @km_di) * @don_gia * @he_so, 0);
        SET @giam    = ROUND(@gia_goc * @ty_le / 100, 0);
        SET @gia_ve  = ROUND((@gia_goc - @giam) / 1000.0, 0) * 1000;

        -- Trạng thái: 30 vé đã soát, 10 vé cuối đã hủy, còn lại đã xuất
        SET @trang_thai = 'DA_XUAT';
        IF @i <= 30  SET @trang_thai = 'DA_SOAT';
        IF @i > 130  SET @trang_thai = 'DA_HUY';

        -- Đơn online: không trả tiền mặt
        SET @pt = 'VIETQR';
        IF @i % 3 = 1 SET @pt = 'CHUYEN_KHOAN';
        IF @i % 3 = 2 SET @pt = 'THE_NGAN_HANG';

        SET @nguoi = @kh1;
        IF @i % 2 = 0 SET @nguoi = @kh2;

        -- Ngày đặt: chuyến đã chạy thì đặt trước 7 ngày
        SET @tao = DATEADD(HOUR, -@i, @now);
        IF @i <= 30 SET @tao = DATEADD(DAY, -7, @gio);

        -- Thêm đơn
        INSERT INTO dbo.don_dat_ve (ma_don, nguoi_dat_id, ho_ten_nguoi_dat, sdt_lien_he,
                                    kenh_ban, tong_tien, het_han_luc, trang_thai, tao_luc)
        SELECT 'DDV-EX-' + @so, id, ho_ten, sdt, 'ONLINE', @gia_ve,
               DATEADD(MINUTE, 10, @tao), 'DA_THANH_TOAN', @tao
        FROM dbo.nguoi_dung WHERE id = @nguoi;
        SET @don = SCOPE_IDENTITY();

        -- Thêm vé
        INSERT INTO dbo.ve (ma_ve, don_dat_ve_id, chuyen_tau_id, cho_ngoi_id, ga_di_id, ga_den_id,
            thu_tu_ga_di, thu_tu_ga_den, phien_ban_gia_id, doi_tuong_id, ho_ten_hk, loai_giay_to,
            so_giay_to, ngay_sinh_hk, gia_goc, so_tien_giam, gia_ve, trang_thai, soat_ve_luc)
        VALUES ('VE-EX-' + @so, @don, @ct, @cho, @ga_di, @ga_den,
            @di, @den, @pbg, @dt, N'Hành khách ' + @so, 'CCCD',
            'EX' + @so, '2000-01-01', @gia_goc, @giam, @gia_ve, @trang_thai,
            CASE WHEN @trang_thai = 'DA_SOAT' THEN DATEADD(MINUTE, -15, @gio_len) END);

        -- Thanh toán trong thời hạn giữ chỗ 10 phút (BR04)
        INSERT INTO dbo.thanh_toan (don_dat_ve_id, phuong_thuc, so_tien, request_key, thanh_toan_luc)
        VALUES (@don, @pt, @gia_ve, 'REQ-EX-' + @so, DATEADD(MINUTE, 5, @tao));

        SET @i = @i + 1;
    END;

    DROP TABLE #ghe;

    -- Khóa ghế cho vé còn hiệu lực
    INSERT INTO dbo.giu_cho_doan (chuyen_tau_id, cho_ngoi_id, thu_tu_doan, ve_id)
    SELECT v.chuyen_tau_id, v.cho_ngoi_id, l.thu_tu_dung, v.id
    FROM dbo.ve v
    JOIN dbo.lich_trinh_ga l ON l.chuyen_tau_id = v.chuyen_tau_id
                            AND l.thu_tu_dung >= v.thu_tu_ga_di
                            AND l.thu_tu_dung <  v.thu_tu_ga_den
    WHERE v.ma_ve LIKE 'VE-EX-%' AND v.trang_thai <> 'DA_HUY';

    -- 10 vé hủy: tạo yêu cầu hoàn vé (phí 10%)
    INSERT INTO dbo.yeu_cau_hoan_doi (ve_cu_id, nhan_vien_duyet_id, loai_yeu_cau, trang_thai,
                                      ty_le_phi, phi_phat, tien_hoan_tra, thuc_hien_luc)
    SELECT id, @nv1, 'HOAN_VE', 'DA_DUYET', 10,
           ROUND(gia_ve * 0.1, -3), gia_ve - ROUND(gia_ve * 0.1, -3), @now
    FROM dbo.ve
    WHERE ma_ve LIKE 'VE-EX-%' AND trang_thai = 'DA_HUY';

    -- ... và dòng hoàn tiền tương ứng
    INSERT INTO dbo.thanh_toan (don_dat_ve_id, phuong_thuc, so_tien, request_key, trang_thai, thanh_toan_luc)
    SELECT v.don_dat_ve_id, 'CHUYEN_KHOAN', y.tien_hoan_tra, 'RF-' + v.ma_ve, 'HOAN_TIEN', @now
    FROM dbo.yeu_cau_hoan_doi y
    JOIN dbo.ve v ON v.id = y.ve_cu_id
    WHERE v.ma_ve LIKE 'VE-EX-%';

    -- ============ PHẦN 3: 15.000 DÒNG DỮ LIỆU HIỆU NĂNG ============
    -- nguoi_dung 2000 | chuyen_tau 300 | chuyen_tau_toa_xe 900 | lich_trinh_ga 2400
    -- ca_ban_ve 500   | don_dat_ve 3000 | thanh_toan 3000      | lich_su_audit 2900
    DECLARE @n INT;

    -- 3.1. 2.000 khách hàng
    SET @n = 1;
    WHILE @n <= 2000
    BEGIN
        SET @so = RIGHT('00000' + CAST(@n AS VARCHAR(5)), 5);
        INSERT INTO dbo.nguoi_dung (ten_dang_nhap, mat_khau_hash, ho_ten, sdt, vai_tro)
        VALUES ('perf' + @so, N'hash_demo', N'Khách ' + @so, '07000' + @so, 'A04');
        SET @n = @n + 1;
    END;

    -- 3.2. 300 chuyến tàu (kèm toa và lịch trình), để trạng thái CHUA_MO_BAN
    SET @n = 1;
    WHILE @n <= 300
    BEGIN
        SET @so   = RIGHT('00000' + CAST(@n AS VARCHAR(5)), 5);
        SET @ngay = DATEADD(DAY, @n + 30, CAST(@now AS DATE));
        SET @gio  = TODATETIMEOFFSET(DATEADD(HOUR, 8, CAST(@ngay AS DATETIME2(0))), '+07:00');

        IF @n % 3 = 1      SELECT @tuyen = id FROM dbo.tuyen_duong_sat WHERE ma_tuyen = 'BN_NAM';
        ELSE IF @n % 3 = 2 SELECT @tuyen = id FROM dbo.tuyen_duong_sat WHERE ma_tuyen = 'BN_BAC';
        ELSE               SELECT @tuyen = id FROM dbo.tuyen_duong_sat WHERE ma_tuyen = 'HN_VI';

        INSERT INTO dbo.chuyen_tau (mac_tau, tuyen_id, ngay_khoi_hanh, gio_khoi_hanh)
        VALUES ('PF' + @so, @tuyen, @ngay, @gio);
        SET @ct = SCOPE_IDENTITY();

        INSERT INTO dbo.chuyen_tau_toa_xe (chuyen_tau_id, toa_xe_id, so_thu_tu_toa)
        SELECT @ct, id, ROW_NUMBER() OVER (ORDER BY id)
        FROM dbo.toa_xe;

        INSERT INTO dbo.lich_trinh_ga (chuyen_tau_id, thu_tu_dung, ga_id, km_tich_luy, gio_den, gio_di)
        SELECT @ct, l.thu_tu_dung, l.ga_id, l.km_tich_luy,
               CASE WHEN l.thu_tu_dung = 1 THEN NULL
                    ELSE DATEADD(MINUTE, l.phut_tu_ga_dau, @gio) END,
               CASE WHEN l.ga_id = t.ga_cuoi_id THEN NULL
                    WHEN l.thu_tu_dung = 1 THEN @gio
                    ELSE DATEADD(MINUTE, l.phut_tu_ga_dau + 5, @gio) END
        FROM dbo.lo_trinh_tuyen l
        JOIN dbo.tuyen_duong_sat t ON t.id = l.tuyen_id
        WHERE l.tuyen_id = @tuyen;

        SET @n = @n + 1;
    END;

    -- 3.3. 500 ca bán vé đã đóng
    SET @n = 1;
    WHILE @n <= 500
    BEGIN
        INSERT INTO dbo.ca_ban_ve (nhan_vien_id, ga_id, mo_ca_luc, dong_ca_luc,
                                   tien_dau_ca, tien_kiem_dem, chenh_lech, trang_thai)
        SELECT id, ga_cong_tac_id, DATEADD(DAY, -@n, @now),
               DATEADD(HOUR, 8, DATEADD(DAY, -@n, @now)),
               5000000, 5000000, 0, 'DA_DONG'
        FROM dbo.nguoi_dung WHERE id = @nv1;
        SET @n = @n + 1;
    END;

    -- 3.4. 3.000 đơn hết hạn, mỗi đơn 1 lần thanh toán lỗi; 2.900 đơn đầu có audit
    SET @n = 1;
    WHILE @n <= 3000
    BEGIN
        SET @so  = RIGHT('00000' + CAST(@n AS VARCHAR(5)), 5);
        SET @tao = DATEADD(HOUR, -@n, @now);      -- rải đều theo thời gian
        SELECT @nguoi = id FROM dbo.nguoi_dung
        WHERE ten_dang_nhap = 'perf' + RIGHT('00000' + CAST((@n - 1) % 2000 + 1 AS VARCHAR(5)), 5);

        INSERT INTO dbo.don_dat_ve (ma_don, nguoi_dat_id, ho_ten_nguoi_dat, sdt_lien_he,
                                    kenh_ban, tong_tien, het_han_luc, trang_thai, tao_luc)
        SELECT 'PERF-DDV-' + @so, id, ho_ten, sdt, 'ONLINE', 200000,
               DATEADD(MINUTE, 10, @tao), 'HET_HAN', @tao
        FROM dbo.nguoi_dung WHERE id = @nguoi;
        SET @don = SCOPE_IDENTITY();

        INSERT INTO dbo.thanh_toan (don_dat_ve_id, phuong_thuc, so_tien, request_key, trang_thai, thanh_toan_luc)
        VALUES (@don, 'VIETQR', 200000, 'PERF-REQ-' + @so, 'THAT_BAI', DATEADD(MINUTE, 5, @tao));

        IF @n <= 2900
            INSERT INTO dbo.lich_su_audit (ten_bang, ma_ban_ghi, hanh_dong, du_lieu_cu, du_lieu_moi, thoi_gian)
            VALUES ('don_dat_ve', CAST(@don AS NVARCHAR(100)), 'UPDATE',
                    N'{"trang_thai":"GIU_CHO"}', N'{"trang_thai":"HET_HAN"}',
                    DATEADD(MINUTE, 11, @tao));

        SET @n = @n + 1;
    END;

    COMMIT TRANSACTION;
    PRINT N'Nạp dữ liệu thành công.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- ===================== KIỂM TRA KẾT QUẢ =====================
SELECT trang_thai, COUNT(*) AS so_ve FROM dbo.ve GROUP BY trang_thai;
SELECT COUNT(*) AS tong_so_ve FROM dbo.ve;   -- phải là 150

SELECT t.name AS ten_bang, SUM(p.rows) AS so_dong
FROM sys.tables t
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
GROUP BY t.name
ORDER BY t.name;
GO
