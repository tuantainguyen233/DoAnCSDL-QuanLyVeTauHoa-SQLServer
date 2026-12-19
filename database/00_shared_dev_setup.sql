-- ============================================================================
-- Đồ án CSDL (DC3HT53) - Nhóm 10 (75DCHT22 - UTT) | Đề cương v10
-- Khởi tạo CSDL dùng chung trên Microsoft SQL Server 2022 (COMPATIBILITY_LEVEL = 160)
-- Chạy trực tiếp trên SSMS (F5) để tạo mới 20 bảng 3NF + dữ liệu mẫu đầy đủ ca biên.
-- ============================================================================

USE master;
GO

IF DB_ID(N'quan_ly_ve_tau_hoa') IS NOT NULL
BEGIN
    ALTER DATABASE quan_ly_ve_tau_hoa SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE quan_ly_ve_tau_hoa;
END;
GO

CREATE DATABASE quan_ly_ve_tau_hoa;
GO

ALTER DATABASE quan_ly_ve_tau_hoa SET COMPATIBILITY_LEVEL = 160;
GO

USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ============================================================================
-- PHẦN A: 20 BẢNG CHUẨN 3NF & RÀNG BUỘC TOÀN VẸN (BR01–BR15)
-- Ghi chú: Cụm 5 tạo trước Cụm 4 để khai báo trực tiếp khóa ngoại tham chiếu
-- nguoi_dung và ca_ban_ve; mọi khóa ngoại dùng ON DELETE NO ACTION (BR15).
-- ============================================================================

-- === CỤM 1: HẠ TẦNG ĐƯỜNG SẮT (01 -> 04) ===

-- 01. Danh mục tỉnh/thành phố
CREATE TABLE dbo.tinh_tp (
    id       BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_tinh_tp PRIMARY KEY,
    ma_tinh  VARCHAR(20)          NOT NULL UNIQUE,
    ten_tinh NVARCHAR(100)        NOT NULL
);

-- 02. Danh mục ga tàu trên toàn mạng lưới
CREATE TABLE dbo.ga_tau (
    id         BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_ga_tau PRIMARY KEY,
    ma_ga      VARCHAR(20)          NOT NULL UNIQUE,
    ten_ga     NVARCHAR(100)        NOT NULL,
    tinh_tp_id BIGINT               NOT NULL REFERENCES dbo.tinh_tp(id) ON DELETE NO ACTION,
    dia_chi    NVARCHAR(255)        NULL,
    trang_thai VARCHAR(20)          NOT NULL DEFAULT 'HOAT_DONG' CHECK (trang_thai IN ('HOAT_DONG', 'TAM_DUNG'))
);

-- 03. Tuyến đường sắt (hỗ trợ đa tuyến, hai chiều độc lập)
CREATE TABLE dbo.tuyen_duong_sat (
    id         BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_tuyen_duong_sat PRIMARY KEY,
    ma_tuyen   VARCHAR(20)          NOT NULL UNIQUE,
    ten_tuyen  NVARCHAR(150)        NOT NULL,
    ga_dau_id  BIGINT               NOT NULL REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    ga_cuoi_id BIGINT               NOT NULL REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    tong_km    INT                  NOT NULL CHECK (tong_km > 0),
    CHECK (ga_dau_id <> ga_cuoi_id)
);

-- 04. Lộ trình ga mẫu của tuyến (cấu hình động N ga, N >= 2)
CREATE TABLE dbo.lo_trinh_tuyen (
    tuyen_id       BIGINT NOT NULL REFERENCES dbo.tuyen_duong_sat(id) ON DELETE NO ACTION,
    thu_tu_dung    INT    NOT NULL CHECK (thu_tu_dung >= 1),
    ga_id          BIGINT NOT NULL REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    km_tich_luy    INT    NOT NULL CHECK (km_tich_luy >= 0),
    phut_tu_ga_dau INT    NOT NULL CHECK (phut_tu_ga_dau >= 0),
    CONSTRAINT pk_lo_trinh_tuyen PRIMARY KEY (tuyen_id, thu_tu_dung),
    UNIQUE (tuyen_id, ga_id)
);

-- === CỤM 2: TOA XE & CHỖ NGỒI ĐỘNG (05 -> 07) ===

-- 05. Hạng chỗ / Hạng toa (NMDH, BnL, AnL)
CREATE TABLE dbo.hang_cho (
    id              BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_hang_cho PRIMARY KEY,
    ma_hang         VARCHAR(20)          NOT NULL UNIQUE,
    ten_hang        NVARCHAR(100)        NOT NULL,
    mo_ta           NVARCHAR(255)        NULL,
    so_cho_mac_dinh INT                  NOT NULL CHECK (so_cho_mac_dinh > 0)
);

-- 06. Toa xe vật lý gắn hạng chỗ
CREATE TABLE dbo.toa_xe (
    id          BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_toa_xe PRIMARY KEY,
    ma_toa      VARCHAR(20)          NOT NULL UNIQUE,
    hang_cho_id BIGINT               NOT NULL REFERENCES dbo.hang_cho(id) ON DELETE NO ACTION,
    ten_toa     NVARCHAR(100)        NOT NULL,
    trang_thai  VARCHAR(20)          NOT NULL DEFAULT 'HOAT_DONG' CHECK (trang_thai IN ('HOAT_DONG', 'BAO_TRI'))
);

-- 07. Chỗ ngồi/giường động (BR03: không lưu trạng thái bán tĩnh; ghế ngồi có tang_giuong NULL; hỗ trợ BAO_TRI)
CREATE TABLE dbo.cho_ngoi (
    id          BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_cho_ngoi PRIMARY KEY,
    toa_xe_id   BIGINT               NOT NULL REFERENCES dbo.toa_xe(id) ON DELETE NO ACTION,
    so_cho      VARCHAR(10)          NOT NULL,
    so_khoang   INT                  NULL CHECK (so_khoang IS NULL OR so_khoang >= 1),
    tang_giuong TINYINT              NULL CHECK (tang_giuong IS NULL OR tang_giuong BETWEEN 1 AND 3),
    he_so_tang  DECIMAL(4,2)         NOT NULL DEFAULT 1.00 CHECK (he_so_tang > 0),
    trang_thai  VARCHAR(20)          NOT NULL DEFAULT 'HOAT_DONG' CHECK (trang_thai IN ('HOAT_DONG', 'BAO_TRI')),
    UNIQUE (toa_xe_id, so_cho)
);

-- === CỤM 3: LỊCH CHẠY & BẢNG GIÁ (08 -> 12) ===

-- 08. Chuyến tàu vận hành theo ngày (BR06: gio_khoi_hanh dùng DATETIMEOFFSET(0) xuyên đêm +07:00)
CREATE TABLE dbo.chuyen_tau (
    id             BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_chuyen_tau PRIMARY KEY,
    mac_tau        VARCHAR(20)          NOT NULL,
    tuyen_id       BIGINT               NOT NULL REFERENCES dbo.tuyen_duong_sat(id) ON DELETE NO ACTION,
    ngay_khoi_hanh DATE                 NOT NULL,
    gio_khoi_hanh  DATETIMEOFFSET(0)    NOT NULL,
    trang_thai     VARCHAR(20)          NOT NULL DEFAULT 'CHUA_MO_BAN'
                   CHECK (trang_thai IN ('CHUA_MO_BAN', 'MO_BAN', 'DONG_BAN', 'DANG_CHAY', 'HOAN_THANH', 'DA_HUY')),
    UNIQUE (mac_tau, ngay_khoi_hanh)
);

-- 09. Ghép toa xe vào từng chuyến tàu theo thứ tự toa
CREATE TABLE dbo.chuyen_tau_toa_xe (
    chuyen_tau_id BIGINT NOT NULL REFERENCES dbo.chuyen_tau(id) ON DELETE NO ACTION,
    toa_xe_id     BIGINT NOT NULL REFERENCES dbo.toa_xe(id) ON DELETE NO ACTION,
    so_thu_tu_toa INT    NOT NULL CHECK (so_thu_tu_toa >= 1),
    CONSTRAINT pk_chuyen_tau_toa_xe PRIMARY KEY (chuyen_tau_id, toa_xe_id),
    UNIQUE (chuyen_tau_id, so_thu_tu_toa)
);

-- 10. Lịch trình ga thực tế của chuyến tàu (BR01, BR06: bất biến sau khi MO_BAN; ga đầu gio_den NULL, ga cuối gio_di NULL)
CREATE TABLE dbo.lich_trinh_ga (
    chuyen_tau_id BIGINT            NOT NULL REFERENCES dbo.chuyen_tau(id) ON DELETE NO ACTION,
    thu_tu_dung   INT               NOT NULL CHECK (thu_tu_dung >= 1),
    ga_id         BIGINT            NOT NULL REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    km_tich_luy   INT               NOT NULL CHECK (km_tich_luy >= 0),
    gio_den       DATETIMEOFFSET(0) NULL,
    gio_di        DATETIMEOFFSET(0) NULL,
    CONSTRAINT pk_lich_trinh_ga      PRIMARY KEY (chuyen_tau_id, thu_tu_dung),
    CONSTRAINT uq_lich_trinh_ga_3col UNIQUE (chuyen_tau_id, thu_tu_dung, ga_id),
    UNIQUE (chuyen_tau_id, ga_id),
    CHECK (gio_den IS NOT NULL OR gio_di IS NOT NULL),
    CHECK (gio_den IS NULL OR gio_di IS NULL OR gio_di >= gio_den)
);

-- 11. Lịch sử phiên bản giá theo tuyến & hạng chỗ (BR07: khoảng [tu_ngay, den_ngay) không trùng nhau)
CREATE TABLE dbo.phien_ban_gia (
    id          BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_phien_ban_gia PRIMARY KEY,
    tuyen_id    BIGINT               NOT NULL REFERENCES dbo.tuyen_duong_sat(id) ON DELETE NO ACTION,
    hang_cho_id BIGINT               NOT NULL REFERENCES dbo.hang_cho(id) ON DELETE NO ACTION,
    don_gia_km  DECIMAL(12,0)        NOT NULL CHECK (don_gia_km > 0),
    tu_ngay     DATE                 NOT NULL,
    den_ngay    DATE                 NOT NULL,
    trang_thai  VARCHAR(20)          NOT NULL DEFAULT 'HOAT_DONG' CHECK (trang_thai IN ('HOAT_DONG', 'NGUNG_AP_DUNG')),
    CHECK (den_ngay > tu_ngay)
);

-- 12. Đối tượng hành khách & chính sách giảm giá (BR09: trẻ em < 6 có chiem_cho = 0)
CREATE TABLE dbo.doi_tuong_khach (
    id            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_doi_tuong_khach PRIMARY KEY,
    ma_doi_tuong  VARCHAR(30)          NOT NULL UNIQUE,
    ten_doi_tuong NVARCHAR(100)        NOT NULL,
    ty_le_giam    DECIMAL(5,2)         NOT NULL CHECK (ty_le_giam BETWEEN 0 AND 100),
    chiem_cho     BIT                  NOT NULL DEFAULT 1
);

-- === CỤM 5: TÀI KHOẢN, CA QUẦY & KIỂM TOÁN (18 -> 20) ===

-- 18. Tài khoản người dùng hệ thống (4 vai trò A01–A04; sdt & email dùng Filtered Unique Index)
CREATE TABLE dbo.nguoi_dung (
    id             BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_nguoi_dung PRIMARY KEY,
    ten_dang_nhap  VARCHAR(50)          NOT NULL UNIQUE,
    mat_khau_hash  NVARCHAR(255)        NOT NULL,
    ho_ten         NVARCHAR(100)        NOT NULL,
    sdt            VARCHAR(15)          NULL CHECK (sdt IS NULL OR sdt LIKE '0[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'),
    email          NVARCHAR(150)        NULL,
    vai_tro        VARCHAR(10)          NOT NULL CHECK (vai_tro IN ('A01', 'A02', 'A03', 'A04')),
    ga_cong_tac_id BIGINT               NULL REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    trang_thai     VARCHAR(20)          NOT NULL DEFAULT 'HOAT_DONG' CHECK (trang_thai IN ('HOAT_DONG', 'KHOA'))
);

CREATE UNIQUE INDEX uq_nguoi_dung_sdt   ON dbo.nguoi_dung(sdt)   WHERE sdt   IS NOT NULL;
CREATE UNIQUE INDEX uq_nguoi_dung_email ON dbo.nguoi_dung(email) WHERE email IS NOT NULL;

-- 19. Ca bán vé tại quầy (BR14: Filtered Unique Index bảo đảm mỗi nhân viên chỉ mở tối đa 1 ca DANG_MO)
CREATE TABLE dbo.ca_ban_ve (
    id            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_ca_ban_ve PRIMARY KEY,
    nhan_vien_id  BIGINT               NOT NULL REFERENCES dbo.nguoi_dung(id) ON DELETE NO ACTION,
    ga_id         BIGINT               NOT NULL REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    mo_ca_luc     DATETIMEOFFSET(0)    NOT NULL DEFAULT SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00'),
    dong_ca_luc   DATETIMEOFFSET(0)    NULL,
    tien_dau_ca   DECIMAL(18,0)        NOT NULL DEFAULT 0 CHECK (tien_dau_ca >= 0),
    tien_kiem_dem DECIMAL(18,0)        NULL CHECK (tien_kiem_dem IS NULL OR tien_kiem_dem >= 0),
    chenh_lech    DECIMAL(18,0)        NULL,
    trang_thai    VARCHAR(20)          NOT NULL DEFAULT 'DANG_MO' CHECK (trang_thai IN ('DANG_MO', 'DA_DONG')),
    CHECK (dong_ca_luc IS NULL OR dong_ca_luc >= mo_ca_luc)
);

CREATE UNIQUE INDEX uq_ca_ban_ve_dang_mo ON dbo.ca_ban_ve(nhan_vien_id) WHERE trang_thai = 'DANG_MO';

-- 20. Nhật ký kiểm toán Audit Log dạng JSON (BR15: kiểm tra tính hợp lệ bằng ISJSON)
CREATE TABLE dbo.lich_su_audit (
    id                 BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_lich_su_audit PRIMARY KEY,
    nguoi_thuc_hien_id BIGINT               NULL REFERENCES dbo.nguoi_dung(id) ON DELETE NO ACTION,
    ten_bang           VARCHAR(100)         NOT NULL,
    ma_ban_ghi         NVARCHAR(100)        NOT NULL,
    hanh_dong          VARCHAR(20)          NOT NULL CHECK (hanh_dong IN ('INSERT', 'UPDATE', 'DELETE')),
    du_lieu_cu         NVARCHAR(MAX)        NULL CHECK (du_lieu_cu  IS NULL OR ISJSON(du_lieu_cu)  = 1),
    du_lieu_moi        NVARCHAR(MAX)        NULL CHECK (du_lieu_moi IS NULL OR ISJSON(du_lieu_moi) = 1),
    thoi_gian          DATETIMEOFFSET(0)    NOT NULL DEFAULT SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00')
);

-- === CỤM 4: ĐẶT VÉ, KHÓA ĐOẠN & HẬU MÃI (13 -> 17) ===

-- 13. Đơn đặt vé (BR04: giữ chỗ TTL 10 phút với trạng thái khởi tạo GIU_CHO)
CREATE TABLE dbo.don_dat_ve (
    id               BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_don_dat_ve PRIMARY KEY,
    ma_don           VARCHAR(30)          NOT NULL UNIQUE,
    nguoi_dat_id     BIGINT               NULL REFERENCES dbo.nguoi_dung(id) ON DELETE NO ACTION,
    ca_ban_ve_id     BIGINT               NULL REFERENCES dbo.ca_ban_ve(id) ON DELETE NO ACTION,
    ho_ten_nguoi_dat NVARCHAR(100)        NOT NULL,
    sdt_lien_he      VARCHAR(15)          NOT NULL CHECK (sdt_lien_he LIKE '0[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'),
    email            NVARCHAR(150)        NULL,
    kenh_ban         VARCHAR(20)          NOT NULL CHECK (kenh_ban IN ('ONLINE', 'TAI_QUAY')),
    tong_tien        DECIMAL(18,0)        NOT NULL DEFAULT 0 CHECK (tong_tien >= 0),
    het_han_luc      DATETIMEOFFSET(0)    NOT NULL,
    trang_thai       VARCHAR(20)          NOT NULL DEFAULT 'GIU_CHO'
                     CHECK (trang_thai IN ('GIU_CHO', 'DA_THANH_TOAN', 'HET_HAN', 'DA_HUY')),
    tao_luc          DATETIMEOFFSET(0)    NOT NULL DEFAULT SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00')
);

-- 14. Vé hành khách (BR01: 02 FK ghép 3 cột -> lich_trinh_ga; BR08: chụp cứng giá Snapshot; BR09: trẻ em < 6 cho_ngoi_id NULL)
CREATE TABLE dbo.ve (
    id               BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_ve PRIMARY KEY,
    ma_ve            VARCHAR(30)          NOT NULL UNIQUE,
    don_dat_ve_id    BIGINT               NOT NULL REFERENCES dbo.don_dat_ve(id) ON DELETE NO ACTION,
    chuyen_tau_id    BIGINT               NOT NULL REFERENCES dbo.chuyen_tau(id) ON DELETE NO ACTION,
    cho_ngoi_id      BIGINT               NULL REFERENCES dbo.cho_ngoi(id) ON DELETE NO ACTION,
    ga_di_id         BIGINT               NOT NULL REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    ga_den_id        BIGINT               NOT NULL REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    thu_tu_ga_di     INT                  NOT NULL,
    thu_tu_ga_den    INT                  NOT NULL,
    phien_ban_gia_id BIGINT               NOT NULL REFERENCES dbo.phien_ban_gia(id) ON DELETE NO ACTION,
    doi_tuong_id     BIGINT               NOT NULL REFERENCES dbo.doi_tuong_khach(id) ON DELETE NO ACTION,
    ho_ten_hk        NVARCHAR(100)        NOT NULL,
    loai_giay_to     VARCHAR(30)          NOT NULL CHECK (loai_giay_to IN ('CCCD', 'HO_CHIEU', 'GIAY_KHAI_SINH', 'THE_SV')),
    so_giay_to       VARCHAR(30)          NULL,
    ngay_sinh_hk     DATE                 NULL,
    gia_goc          DECIMAL(18,0)        NOT NULL CHECK (gia_goc >= 0),
    so_tien_giam     DECIMAL(18,0)        NOT NULL CHECK (so_tien_giam >= 0),
    gia_ve           DECIMAL(18,0)        NOT NULL CHECK (gia_ve >= 0),
    trang_thai       VARCHAR(20)          NOT NULL DEFAULT 'GIU_CHO'
                     CHECK (trang_thai IN ('GIU_CHO', 'DA_XUAT', 'DA_SOAT', 'DA_HUY', 'DA_DOI', 'HET_HAN')),
    soat_ve_luc      DATETIMEOFFSET(0)    NULL,
    CONSTRAINT fk_ve_ltg_di  FOREIGN KEY (chuyen_tau_id, thu_tu_ga_di,  ga_di_id)
        REFERENCES dbo.lich_trinh_ga(chuyen_tau_id, thu_tu_dung, ga_id) ON DELETE NO ACTION,
    CONSTRAINT fk_ve_ltg_den FOREIGN KEY (chuyen_tau_id, thu_tu_ga_den, ga_den_id)
        REFERENCES dbo.lich_trinh_ga(chuyen_tau_id, thu_tu_dung, ga_id) ON DELETE NO ACTION,
    CHECK (thu_tu_ga_di < thu_tu_ga_den),
    CHECK (ga_di_id <> ga_den_id)
);

-- 15. Khóa đoạn ghế đa chặng (BR02: PK(chuyen_tau_id, cho_ngoi_id, thu_tu_doan) chống trùng ghế trên các chặng giao nhau)
CREATE TABLE dbo.giu_cho_doan (
    chuyen_tau_id BIGINT            NOT NULL REFERENCES dbo.chuyen_tau(id) ON DELETE NO ACTION,
    cho_ngoi_id   BIGINT            NOT NULL REFERENCES dbo.cho_ngoi(id) ON DELETE NO ACTION,
    thu_tu_doan   INT               NOT NULL CHECK (thu_tu_doan >= 1),
    ve_id         BIGINT            NOT NULL REFERENCES dbo.ve(id) ON DELETE NO ACTION,
    het_han_luc   DATETIMEOFFSET(0) NULL,
    CONSTRAINT pk_giu_cho_doan PRIMARY KEY (chuyen_tau_id, cho_ngoi_id, thu_tu_doan)
);

-- 16. Chứng từ thanh toán (BR10: chống thanh toán trùng nhờ don_dat_ve_id UNIQUE & request_key UNIQUE)
CREATE TABLE dbo.thanh_toan (
    id             BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_thanh_toan PRIMARY KEY,
    don_dat_ve_id  BIGINT               NOT NULL UNIQUE REFERENCES dbo.don_dat_ve(id) ON DELETE NO ACTION,
    ca_ban_ve_id   BIGINT               NULL REFERENCES dbo.ca_ban_ve(id) ON DELETE NO ACTION,
    phuong_thuc    VARCHAR(30)          NOT NULL CHECK (phuong_thuc IN ('TIEN_MAT', 'VIETQR', 'CHUYEN_KHOAN', 'THE_NGAN_HANG')),
    so_tien        DECIMAL(18,0)        NOT NULL CHECK (so_tien >= 0),
    request_key    VARCHAR(100)         NOT NULL UNIQUE,
    trang_thai     VARCHAR(20)          NOT NULL DEFAULT 'THANH_CONG' CHECK (trang_thai IN ('THANH_CONG', 'THAT_BAI', 'HOAN_TIEN')),
    thanh_toan_luc DATETIMEOFFSET(0)    NOT NULL DEFAULT SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00')
);

-- 17. Yêu cầu hoàn vé / đổi vé (BR13: tách bạch HOAN_VE dùng tien_hoan_tra vs DOI_VE dùng tien_chenh_lech +/-)
CREATE TABLE dbo.yeu_cau_hoan_doi (
    id                 BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_yeu_cau_hoan_doi PRIMARY KEY,
    ve_cu_id           BIGINT               NOT NULL UNIQUE REFERENCES dbo.ve(id) ON DELETE NO ACTION,
    ve_moi_id          BIGINT               NULL REFERENCES dbo.ve(id) ON DELETE NO ACTION,
    nhan_vien_duyet_id BIGINT               NULL REFERENCES dbo.nguoi_dung(id) ON DELETE NO ACTION,
    ca_ban_ve_id       BIGINT               NULL REFERENCES dbo.ca_ban_ve(id) ON DELETE NO ACTION,
    loai_yeu_cau       VARCHAR(20)          NOT NULL CHECK (loai_yeu_cau IN ('HOAN_VE', 'DOI_VE')),
    ty_le_phi          DECIMAL(5,2)         NOT NULL CHECK (ty_le_phi BETWEEN 0 AND 100),
    phi_phat           DECIMAL(18,0)        NOT NULL CHECK (phi_phat >= 0),
    tien_hoan_tra      DECIMAL(18,0)        NOT NULL DEFAULT 0 CHECK (tien_hoan_tra >= 0),
    tien_chenh_lech    DECIMAL(18,0)        NOT NULL DEFAULT 0,
    ly_do              NVARCHAR(255)        NULL,
    thuc_hien_luc      DATETIMEOFFSET(0)    NOT NULL DEFAULT SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00'),
    CONSTRAINT ck_ychd_tach_hach_toan CHECK (
        (loai_yeu_cau = 'HOAN_VE' AND ve_moi_id IS NULL AND tien_chenh_lech = 0)
        OR
        (loai_yeu_cau = 'DOI_VE'  AND ve_moi_id IS NOT NULL AND ve_moi_id <> ve_cu_id AND tien_hoan_tra = 0)
    )
);
GO

-- ============================================================================
-- PHẦN B: NẠP DỮ LIỆU MẪU ĐẦY ĐỦ CA BIÊN (ACID TRANSACTION)
-- ============================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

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

    -- 6. 03 chuyến tàu MO_BAN, ghép 3 toa & tự động sinh lich_trinh_ga (ga giữa dừng 5 phút)
    INSERT INTO dbo.chuyen_tau (mac_tau, tuyen_id, ngay_khoi_hanh, gio_khoi_hanh, trang_thai)
    SELECT v.mac, td.id, v.ngay, v.gio, 'MO_BAN'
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

    WITH lt AS (
        SELECT ct.id AS ct_id, l.thu_tu_dung, l.ga_id, l.km_tich_luy, l.phut_tu_ga_dau, ct.gio_khoi_hanh,
               MAX(l.thu_tu_dung) OVER (PARTITION BY ct.id) AS max_tt
        FROM dbo.chuyen_tau ct
        JOIN dbo.lo_trinh_tuyen l ON l.tuyen_id = ct.tuyen_id
    )
    INSERT INTO dbo.lich_trinh_ga (chuyen_tau_id, thu_tu_dung, ga_id, km_tich_luy, gio_den, gio_di)
    SELECT ct_id, thu_tu_dung, ga_id, km_tich_luy,
           CASE WHEN thu_tu_dung = 1      THEN NULL ELSE DATEADD(MINUTE, phut_tu_ga_dau, gio_khoi_hanh) END,
           CASE WHEN thu_tu_dung = max_tt THEN NULL
                WHEN thu_tu_dung = 1      THEN gio_khoi_hanh
                ELSE DATEADD(MINUTE, phut_tu_ga_dau + 5, gio_khoi_hanh) END
    FROM lt;

    -- 7. 07 đơn đặt vé, 10 vé mẫu (Snapshot BR08), 34 dòng giu_cho_doan, 05 thanh_toan, 01 hoàn vé & 01 audit JSON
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

    INSERT INTO dbo.don_dat_ve (ma_don, nguoi_dat_id, ca_ban_ve_id, ho_ten_nguoi_dat, sdt_lien_he, email, kenh_ban, tong_tien, het_han_luc, trang_thai, tao_luc) VALUES
        ('DDV-SE1-001', @kh1, NULL, N'Nguyễn Minh Đức',   '0912345678', N'duc.sv@demo.edu.vn',  'ONLINE',    901000, DATEADD(MINUTE, -45, @now), 'DA_THANH_TOAN', DATEADD(MINUTE, -60, @now)),
        ('DDV-SE1-002', NULL, @ca1, N'Trần Quốc Bảo',     '0911223344', N'bao.tran@demo.vn',    'TAI_QUAY', 1183000, DATEADD(MINUTE, -35, @now), 'DA_THANH_TOAN', DATEADD(MINUTE, -50, @now)),
        ('DDV-SE1-003', @kh2, NULL, N'Hoàng Thị Mai Anh', '0987654321', N'maianh@demo.vn',      'ONLINE',   2658000, DATEADD(MINUTE, -25, @now), 'DA_THANH_TOAN', DATEADD(MINUTE, -40, @now)),
        ('DDV-NA1-004', NULL, @ca1, N'Phạm Văn Hòa',      '0933445566', NULL,                   'TAI_QUAY',  217000, DATEADD(MINUTE, -55, @now), 'DA_THANH_TOAN', DATEADD(MINUTE, -70, @now)),
        ('DDV-SE1-005', @kh1, NULL, N'Đỗ Minh Quân',      '0944556677', N'quan.do@demo.vn',     'ONLINE',    963000, DATEADD(MINUTE,  10, @now), 'GIU_CHO',       DATEADD(MINUTE,  -5, @now)),
        ('DDV-SE2-006', @kh2, NULL, N'Vũ Thu Trang',      '0955667788', N'trang.vu@demo.vn',    'ONLINE',   1029000, DATEADD(MINUTE, -15, @now), 'GIU_CHO',       DATEADD(MINUTE, -30, @now)),
        ('DDV-SE2-007', NULL, @ca1, N'Ngô Đức Thắng',     '0966778899', N'thang.ngo@demo.vn',   'TAI_QUAY', 1691000, DATEADD(MINUTE, -80, @now), 'DA_THANH_TOAN', DATEADD(MINUTE, -95, @now));

    DECLARE @d1 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-SE1-001');
    DECLARE @d2 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-SE1-002');
    DECLARE @d3 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-SE1-003');
    DECLARE @d4 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-NA1-004');
    DECLARE @d5 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-SE1-005');
    DECLARE @d6 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-SE2-006');
    DECLARE @d7 BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don = 'DDV-SE2-007');

    -- BR08: gia_goc giữ nguyên giá thô; làm tròn 1 lần ra gia_ve (hàng nghìn VNĐ); ty_le_giam = 0 => so_tien_giam = 0
    INSERT INTO dbo.ve (
        ma_ve, don_dat_ve_id, chuyen_tau_id, cho_ngoi_id, ga_di_id, ga_den_id, thu_tu_ga_di, thu_tu_ga_den,
        phien_ban_gia_id, doi_tuong_id, ho_ten_hk, loai_giay_to, so_giay_to, ngay_sinh_hk,
        gia_goc, so_tien_giam, gia_ve, trang_thai, soat_ve_luc
    ) VALUES
        -- Nối chặng 1 (đối chứng 901.000đ): 791km * 1100 * 1.15 = 1,000,615; giảm 10% -> 901,000
        ('VE-SE1-001', @d1, @se1, @c_bnl1,  @g_hn, @g_dn, 1,  7, @p_nam_bl, @dt_sv,  N'Nguyễn Minh Đức',   'THE_SV',         'SV20250001',   '2005-05-15', 1000615,  99615,  901000, 'DA_XUAT', NULL),
        -- Nối chặng 2 trên CÙNG giường BnL #01 (đoạn 7..9 không đè 1..6): 935km * 1100 * 1.15 = 1,182,775 -> 1,183,000
        ('VE-SE1-002', @d2, @se1, @c_bnl1,  @g_dn, @g_sg, 7, 10, @p_nam_bl, @dt_nl,  N'Trần Quốc Bảo',     'CCCD',           '048092001234', '1992-08-20', 1182775,      0, 1183000, 'DA_XUAT', NULL),
        -- Đơn gia đình: 1 Người lớn + 1 Trẻ em < 6 (BR09: cho_ngoi_id NULL, không chèn giu_cho_doan)
        ('VE-SE1-003', @d3, @se1, @c_anl1,  @g_hn, @g_sg, 1, 10, @p_nam_al, @dt_nl,  N'Hoàng Thị Mai Anh', 'CCCD',           '001194005678', '1994-03-12', 2658040,      0, 2658000, 'DA_XUAT', NULL),
        ('VE-SE1-004', @d3, @se1, NULL,     @g_hn, @g_sg, 1, 10, @p_nam_al, @dt_te0, N'Hoàng Gia Bảo',     'GIAY_KHAI_SINH', 'KS-2023-0088', '2023-07-01',       0,      0,       0, 'DA_XUAT', NULL),
        -- Vé đã soát (DA_SOAT) trên tuyến ngắn 4 ga NA1: 319km * 800 = 255,200; giảm 15% -> 217,000
        ('VE-NA1-005', @d4, @na1, @c_nmdh1, @g_hn, @g_vi, 1,  4, @p_vi_nm,  @dt_nct, N'Phạm Văn Hòa',      'CCCD',           '038058009911', '1958-11-05',  255200,  38200,  217000, 'DA_SOAT', DATEADD(MINUTE, -30, @now)),
        -- 02 vé GIU_CHO còn hạn TTL +10p (BR04)
        ('VE-SE1-006', @d5, @se1, @c_nmdh2, @g_hn, @g_hu, 1,  6, @p_nam_nm, @dt_nl,  N'Đỗ Minh Quân',      'CCCD',           '001089004321', '1989-02-14',  550400,      0,  550000, 'GIU_CHO', NULL),
        ('VE-SE1-007', @d5, @se1, @c_nmdh3, @g_hn, @g_hu, 1,  6, @p_nam_nm, @dt_te6, N'Đỗ Bảo Ngọc',       'GIAY_KHAI_SINH', 'KS-2018-0192', '2018-09-10',  550400, 137400,  413000, 'GIU_CHO', NULL),
        -- 02 vé GIU_CHO quá hạn -15p (1 Người lớn + 1 Trẻ em < 6) để test Lazy Cleanup
        ('VE-SE2-008', @d6, @se2, @c_bnl3,  @g_sg, @g_dn, 1,  4, @p_bac_bl, @dt_nl,  N'Vũ Thu Trang',      'CCCD',           '079195007788', '1995-06-22', 1028500,      0, 1029000, 'GIU_CHO', NULL),
        ('VE-SE2-009', @d6, @se2, NULL,     @g_sg, @g_dn, 1,  4, @p_bac_bl, @dt_te0, N'Vũ Minh Khôi',      'GIAY_KHAI_SINH', 'KS-2024-0311', '2024-01-18',       0,      0,       0, 'GIU_CHO', NULL),
        -- 01 vé đã hoàn (DA_HUY, không còn khóa đoạn): 1726km * 1400 = 2,416,400; giảm 30% -> 1,691,000
        ('VE-SE2-010', @d7, @se2, @c_anl3,  @g_sg, @g_hn, 1, 10, @p_bac_al, @dt_tb,  N'Ngô Đức Thắng',     'CCCD',           '030065003344', '1965-04-30', 2416400, 725400, 1691000, 'DA_HUY',  NULL);

    -- BR02: Sinh 34 đoạn khóa ghế bằng GENERATE_SERIES (loại trừ trẻ em < 6 & vé DA_HUY)
    INSERT INTO dbo.giu_cho_doan (chuyen_tau_id, cho_ngoi_id, thu_tu_doan, ve_id, het_han_luc)
    SELECT v.chuyen_tau_id, v.cho_ngoi_id, gs.value, v.id,
           CASE WHEN v.trang_thai = 'GIU_CHO' THEN d.het_han_luc ELSE NULL END
    FROM dbo.ve v
    JOIN dbo.don_dat_ve d ON d.id = v.don_dat_ve_id
    CROSS APPLY GENERATE_SERIES(v.thu_tu_ga_di, v.thu_tu_ga_den - 1) AS gs
    WHERE v.cho_ngoi_id IS NOT NULL
      AND v.trang_thai IN ('GIU_CHO', 'DA_XUAT', 'DA_SOAT');

    -- BR10: 05 chứng từ thanh toán phủ đủ 4 phương thức (TIEN_MAT, VIETQR, CHUYEN_KHOAN, THE_NGAN_HANG)
    INSERT INTO dbo.thanh_toan (don_dat_ve_id, ca_ban_ve_id, phuong_thuc, so_tien, request_key, thanh_toan_luc) VALUES
        (@d1, NULL, 'CHUYEN_KHOAN',   901000, 'REQ-SEED-001', DATEADD(MINUTE, -58, @now)),
        (@d2, @ca1, 'TIEN_MAT',      1183000, 'REQ-SEED-002', DATEADD(MINUTE, -48, @now)),
        (@d3, NULL, 'VIETQR',        2658000, 'REQ-SEED-003', DATEADD(MINUTE, -38, @now)),
        (@d4, @ca1, 'TIEN_MAT',       217000, 'REQ-SEED-004', DATEADD(MINUTE, -68, @now)),
        (@d7, @ca1, 'THE_NGAN_HANG', 1691000, 'REQ-SEED-007', DATEADD(MINUTE, -90, @now));

    -- BR13: 01 yêu cầu hoàn vé mẫu cho VE-SE2-010 (phạt 10% trước giờ tàu chạy > 24h)
    DECLARE @ve10 BIGINT = (SELECT id FROM dbo.ve WHERE ma_ve = 'VE-SE2-010');

    INSERT INTO dbo.yeu_cau_hoan_doi (
        ve_cu_id, ve_moi_id, nhan_vien_duyet_id, ca_ban_ve_id,
        loai_yeu_cau, ty_le_phi, phi_phat, tien_hoan_tra, tien_chenh_lech, ly_do, thuc_hien_luc
    ) VALUES (
        @ve10, NULL, @nv1, @ca1,
        'HOAN_VE', 10.00, 169000, 1522000, 0,
        N'Hành khách thay đổi lịch trình trước giờ tàu chạy > 24 giờ',
        DATEADD(MINUTE, -40, @now)
    );

    -- BR15: 01 dòng Audit Log mẫu khớp Trigger v10 trên yeu_cau_hoan_doi (INSERT, du_lieu_cu = NULL)
    DECLARE @ychd_id  BIGINT        = SCOPE_IDENTITY();
    DECLARE @json_moi NVARCHAR(MAX) = (
        SELECT id, ve_cu_id, loai_yeu_cau, ty_le_phi, phi_phat, tien_hoan_tra, tien_chenh_lech
        FROM dbo.yeu_cau_hoan_doi
        WHERE id = @ychd_id
        FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
    );

    INSERT INTO dbo.lich_su_audit (nguoi_thuc_hien_id, ten_bang, ma_ban_ghi, hanh_dong, du_lieu_cu, du_lieu_moi, thoi_gian)
    VALUES (@nv1, 'yeu_cau_hoan_doi', CAST(@ychd_id AS NVARCHAR(100)), 'INSERT', NULL, @json_moi, DATEADD(MINUTE, -40, @now));

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- ============================================================================
-- PHẦN C: THỐNG KÊ KIỂM CHỨNG 20 BẢNG & ĐỐI CHỨNG 02 VÉ NỐI CHẶNG
-- ============================================================================

-- 1. Thống kê số dòng của đủ 20 bảng (kèm kiểm tra COMPATIBILITY_LEVEL = 160)
SELECT
    ROW_NUMBER() OVER (ORDER BY t.name) AS stt,
    t.name                              AS ten_bang,
    SUM(p.rows)                         AS so_dong,
    (SELECT compatibility_level FROM sys.databases WHERE database_id = DB_ID()) AS compat_level
FROM sys.tables t
JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
GROUP BY t.name
ORDER BY t.name;

-- 2. Đối chứng 02 vé nối chặng trên CÙNG giường TOA-BnL-01 (#01) tàu SE1
SELECT
    v.ma_ve, v.ho_ten_hk,
    gdi.ma_ga + N'(' + CAST(v.thu_tu_ga_di AS NVARCHAR(5)) + N') -> '
        + gden.ma_ga + N'(' + CAST(v.thu_tu_ga_den AS NVARCHAR(5)) + N')' AS chang_di,
    v.gia_goc, v.so_tien_giam, v.gia_ve, v.trang_thai,
    MIN(g.thu_tu_doan) AS tu_doan, MAX(g.thu_tu_doan) AS den_doan, COUNT(g.thu_tu_doan) AS so_doan
FROM dbo.ve v
JOIN dbo.ga_tau gdi     ON gdi.id  = v.ga_di_id
JOIN dbo.ga_tau gden    ON gden.id = v.ga_den_id
JOIN dbo.giu_cho_doan g ON g.ve_id = v.id
WHERE v.ma_ve IN ('VE-SE1-001', 'VE-SE1-002')
GROUP BY v.ma_ve, v.ho_ten_hk, gdi.ma_ga, v.thu_tu_ga_di, gden.ma_ga, v.thu_tu_ga_den,
         v.gia_goc, v.so_tien_giam, v.gia_ve, v.trang_thai
ORDER BY tu_doan;
GO
