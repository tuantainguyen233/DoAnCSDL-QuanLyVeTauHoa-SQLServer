
USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO


-- 01. Danh mục tỉnh/thành phố
CREATE TABLE dbo.tinh_tp (
    id       BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_tinh_tp PRIMARY KEY,
    ma_tinh  VARCHAR(20)          NOT NULL CONSTRAINT uq_tinh_tp_ma_tinh UNIQUE,
    ten_tinh NVARCHAR(100)        NOT NULL
);

-- 02. Danh mục ga tàu trên toàn mạng lưới
CREATE TABLE dbo.ga_tau (
    id         BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_ga_tau PRIMARY KEY,
    ma_ga      VARCHAR(20)          NOT NULL CONSTRAINT uq_ga_tau_ma_ga UNIQUE,
    ten_ga     NVARCHAR(100)        NOT NULL,
    tinh_tp_id BIGINT               NOT NULL CONSTRAINT fk_ga_tau_tinh_tp REFERENCES dbo.tinh_tp(id) ON DELETE NO ACTION,
    dia_chi    NVARCHAR(255)        NULL,
    trang_thai VARCHAR(20)          NOT NULL CONSTRAINT df_ga_tau_trang_thai DEFAULT 'HOAT_DONG'
                                    CONSTRAINT ck_ga_tau_trang_thai CHECK (trang_thai IN ('HOAT_DONG', 'TAM_DUNG'))
);

-- 03. Tuyến đường sắt (hỗ trợ đa tuyến, hai chiều độc lập)
CREATE TABLE dbo.tuyen_duong_sat (
    id         BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_tuyen_duong_sat PRIMARY KEY,
    ma_tuyen   VARCHAR(20)          NOT NULL CONSTRAINT uq_tuyen_duong_sat_ma UNIQUE,
    ten_tuyen  NVARCHAR(150)        NOT NULL,
    ga_dau_id  BIGINT               NOT NULL CONSTRAINT fk_tuyen_ga_dau  REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    ga_cuoi_id BIGINT               NOT NULL CONSTRAINT fk_tuyen_ga_cuoi REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    tong_km    INT                  NOT NULL CONSTRAINT ck_tuyen_tong_km CHECK (tong_km > 0),
    CONSTRAINT ck_tuyen_ga_khac_nhau CHECK (ga_dau_id <> ga_cuoi_id)
);

-- 04. Lộ trình ga mẫu của tuyến (cấu hình động N ga, N >= 2)
CREATE TABLE dbo.lo_trinh_tuyen (
    tuyen_id       BIGINT NOT NULL CONSTRAINT fk_lo_trinh_tuyen_tuyen REFERENCES dbo.tuyen_duong_sat(id) ON DELETE NO ACTION,
    thu_tu_dung    INT    NOT NULL CONSTRAINT ck_lo_trinh_thu_tu CHECK (thu_tu_dung >= 1),
    ga_id          BIGINT NOT NULL CONSTRAINT fk_lo_trinh_tuyen_ga REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    km_tich_luy    INT    NOT NULL CONSTRAINT ck_lo_trinh_km   CHECK (km_tich_luy >= 0),
    phut_tu_ga_dau INT    NOT NULL CONSTRAINT ck_lo_trinh_phut CHECK (phut_tu_ga_dau >= 0),
    CONSTRAINT pk_lo_trinh_tuyen PRIMARY KEY (tuyen_id, thu_tu_dung),
    CONSTRAINT uq_lo_trinh_tuyen_ga UNIQUE (tuyen_id, ga_id)
);

-- === CỤM 2: TOA XE & CHỖ NGỒI ĐỘNG (05 -> 07) ===

-- 05. Hạng chỗ / Hạng toa (NMDH, BnL, AnL)
CREATE TABLE dbo.hang_cho (
    id              BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_hang_cho PRIMARY KEY,
    ma_hang         VARCHAR(20)          NOT NULL CONSTRAINT uq_hang_cho_ma UNIQUE,
    ten_hang        NVARCHAR(100)        NOT NULL,
    mo_ta           NVARCHAR(255)        NULL,
    so_cho_mac_dinh INT                  NOT NULL CONSTRAINT ck_hang_cho_so_cho CHECK (so_cho_mac_dinh > 0)
);

-- 06. Toa xe vật lý gắn hạng chỗ
CREATE TABLE dbo.toa_xe (
    id          BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_toa_xe PRIMARY KEY,
    ma_toa      VARCHAR(20)          NOT NULL CONSTRAINT uq_toa_xe_ma UNIQUE,
    hang_cho_id BIGINT               NOT NULL CONSTRAINT fk_toa_xe_hang_cho REFERENCES dbo.hang_cho(id) ON DELETE NO ACTION,
    ten_toa     NVARCHAR(100)        NOT NULL,
    trang_thai  VARCHAR(20)          NOT NULL CONSTRAINT df_toa_xe_trang_thai DEFAULT 'HOAT_DONG'
                                     CONSTRAINT ck_toa_xe_trang_thai CHECK (trang_thai IN ('HOAT_DONG', 'BAO_TRI'))
);

-- 07. Chỗ ngồi/giường động (BR03: không lưu trạng thái bán tĩnh; ghế ngồi có tang_giuong NULL; hỗ trợ BAO_TRI)
CREATE TABLE dbo.cho_ngoi (
    id          BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_cho_ngoi PRIMARY KEY,
    toa_xe_id   BIGINT               NOT NULL CONSTRAINT fk_cho_ngoi_toa_xe REFERENCES dbo.toa_xe(id) ON DELETE NO ACTION,
    so_cho      VARCHAR(10)          NOT NULL,
    so_khoang   INT                  NULL CONSTRAINT ck_cho_ngoi_so_khoang  CHECK (so_khoang IS NULL OR so_khoang >= 1),
    tang_giuong TINYINT              NULL CONSTRAINT ck_cho_ngoi_tang       CHECK (tang_giuong IS NULL OR tang_giuong BETWEEN 1 AND 3),
    he_so_tang  DECIMAL(4,2)         NOT NULL CONSTRAINT df_cho_ngoi_he_so DEFAULT 1.00
                                     CONSTRAINT ck_cho_ngoi_he_so CHECK (he_so_tang > 0),
    trang_thai  VARCHAR(20)          NOT NULL CONSTRAINT df_cho_ngoi_trang_thai DEFAULT 'HOAT_DONG'
                                     CONSTRAINT ck_cho_ngoi_trang_thai CHECK (trang_thai IN ('HOAT_DONG', 'BAO_TRI')),
    CONSTRAINT uq_cho_ngoi_toa_so UNIQUE (toa_xe_id, so_cho)
);

-- === CỤM 3: LỊCH CHẠY & BẢNG GIÁ (08 -> 12) ===

-- 08. Chuyến tàu vận hành theo ngày (BR06: gio_khoi_hanh dùng DATETIMEOFFSET(0) xuyên đêm +07:00)
--     ngay_khoi_hanh được ràng buộc luôn khớp ngày (theo múi giờ của gio_khoi_hanh) để tránh lệch dữ liệu.
CREATE TABLE dbo.chuyen_tau (
    id             BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_chuyen_tau PRIMARY KEY,
    mac_tau        VARCHAR(20)          NOT NULL,
    tuyen_id       BIGINT               NOT NULL CONSTRAINT fk_chuyen_tau_tuyen REFERENCES dbo.tuyen_duong_sat(id) ON DELETE NO ACTION,
    ngay_khoi_hanh DATE                 NOT NULL,
    gio_khoi_hanh  DATETIMEOFFSET(0)    NOT NULL,
    trang_thai     VARCHAR(20)          NOT NULL CONSTRAINT df_chuyen_tau_trang_thai DEFAULT 'CHUA_MO_BAN'
                   CONSTRAINT ck_chuyen_tau_trang_thai CHECK (trang_thai IN ('CHUA_MO_BAN', 'MO_BAN', 'DONG_BAN', 'DANG_CHAY', 'HOAN_THANH', 'DA_HUY')),
    CONSTRAINT uq_chuyen_tau_mac_ngay UNIQUE (mac_tau, ngay_khoi_hanh),
    CONSTRAINT ck_chuyen_tau_ngay_khop_gio CHECK (ngay_khoi_hanh = CAST(gio_khoi_hanh AS DATE))
);

-- 09. Ghép toa xe vào từng chuyến tàu theo thứ tự toa
CREATE TABLE dbo.chuyen_tau_toa_xe (
    chuyen_tau_id BIGINT NOT NULL CONSTRAINT fk_ctt_chuyen_tau REFERENCES dbo.chuyen_tau(id) ON DELETE NO ACTION,
    toa_xe_id     BIGINT NOT NULL CONSTRAINT fk_ctt_toa_xe     REFERENCES dbo.toa_xe(id) ON DELETE NO ACTION,
    so_thu_tu_toa INT    NOT NULL CONSTRAINT ck_ctt_so_thu_tu CHECK (so_thu_tu_toa >= 1),
    CONSTRAINT pk_chuyen_tau_toa_xe PRIMARY KEY (chuyen_tau_id, toa_xe_id),
    CONSTRAINT uq_ctt_chuyen_thu_tu UNIQUE (chuyen_tau_id, so_thu_tu_toa)
);

-- 10. Lịch trình ga thực tế của chuyến tàu (BR01, BR06: bất biến sau khi MO_BAN - xem trigger cuối Phần A;
--     ga đầu gio_den NULL, ga cuối gio_di NULL)
CREATE TABLE dbo.lich_trinh_ga (
    chuyen_tau_id BIGINT            NOT NULL CONSTRAINT fk_ltg_chuyen_tau REFERENCES dbo.chuyen_tau(id) ON DELETE NO ACTION,
    thu_tu_dung   INT               NOT NULL CONSTRAINT ck_ltg_thu_tu CHECK (thu_tu_dung >= 1),
    ga_id         BIGINT            NOT NULL CONSTRAINT fk_ltg_ga REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    km_tich_luy   INT               NOT NULL CONSTRAINT ck_ltg_km CHECK (km_tich_luy >= 0),
    gio_den       DATETIMEOFFSET(0) NULL,
    gio_di        DATETIMEOFFSET(0) NULL,
    CONSTRAINT pk_lich_trinh_ga      PRIMARY KEY (chuyen_tau_id, thu_tu_dung),
    CONSTRAINT uq_lich_trinh_ga_3col UNIQUE (chuyen_tau_id, thu_tu_dung, ga_id),
    CONSTRAINT uq_lich_trinh_ga_ga   UNIQUE (chuyen_tau_id, ga_id),
    CONSTRAINT ck_ltg_co_gio    CHECK (gio_den IS NOT NULL OR gio_di IS NOT NULL),
    CONSTRAINT ck_ltg_di_sau_den CHECK (gio_den IS NULL OR gio_di IS NULL OR gio_di >= gio_den)
);

-- 11. Lịch sử phiên bản giá theo tuyến & hạng chỗ (BR07: khoảng [tu_ngay, den_ngay) không trùng nhau - xem trigger cuối Phần A)
CREATE TABLE dbo.phien_ban_gia (
    id          BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_phien_ban_gia PRIMARY KEY,
    tuyen_id    BIGINT               NOT NULL CONSTRAINT fk_pbg_tuyen    REFERENCES dbo.tuyen_duong_sat(id) ON DELETE NO ACTION,
    hang_cho_id BIGINT               NOT NULL CONSTRAINT fk_pbg_hang_cho REFERENCES dbo.hang_cho(id) ON DELETE NO ACTION,
    don_gia_km  DECIMAL(12,0)        NOT NULL CONSTRAINT ck_pbg_don_gia CHECK (don_gia_km > 0),
    tu_ngay     DATE                 NOT NULL,
    den_ngay    DATE                 NOT NULL,
    trang_thai  VARCHAR(20)          NOT NULL CONSTRAINT df_pbg_trang_thai DEFAULT 'HOAT_DONG'
                                     CONSTRAINT ck_pbg_trang_thai CHECK (trang_thai IN ('HOAT_DONG', 'NGUNG_AP_DUNG')),
    CONSTRAINT ck_pbg_khoang_ngay CHECK (den_ngay > tu_ngay)
);

-- 12. Đối tượng hành khách & chính sách giảm giá (BR09: trẻ em < 6 có chiem_cho = 0)
CREATE TABLE dbo.doi_tuong_khach (
    id            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_doi_tuong_khach PRIMARY KEY,
    ma_doi_tuong  VARCHAR(30)          NOT NULL CONSTRAINT uq_doi_tuong_khach_ma UNIQUE,
    ten_doi_tuong NVARCHAR(100)        NOT NULL,
    ty_le_giam    DECIMAL(5,2)         NOT NULL CONSTRAINT ck_doi_tuong_ty_le CHECK (ty_le_giam BETWEEN 0 AND 100),
    chiem_cho     BIT                  NOT NULL CONSTRAINT df_doi_tuong_chiem_cho DEFAULT 1
);

-- === CỤM 5: TÀI KHOẢN, CA QUẦY & KIỂM TOÁN (18 -> 20) ===

-- 18. Tài khoản người dùng hệ thống (4 vai trò A01–A04; sdt & email dùng Filtered Unique Index)
--     A03 (nhân viên bán vé) bắt buộc có ga công tác.
CREATE TABLE dbo.nguoi_dung (
    id             BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_nguoi_dung PRIMARY KEY,
    ten_dang_nhap  VARCHAR(50)          NOT NULL CONSTRAINT uq_nguoi_dung_ten_dang_nhap UNIQUE,
    mat_khau_hash  NVARCHAR(255)        NOT NULL,
    ho_ten         NVARCHAR(100)        NOT NULL,
    sdt            VARCHAR(10)          NULL CONSTRAINT ck_nguoi_dung_sdt
                   CHECK (sdt IS NULL OR sdt LIKE '0[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'),
    email          NVARCHAR(150)        NULL,
    vai_tro        VARCHAR(10)          NOT NULL CONSTRAINT ck_nguoi_dung_vai_tro CHECK (vai_tro IN ('A01', 'A02', 'A03', 'A04')),
    ga_cong_tac_id BIGINT               NULL CONSTRAINT fk_nguoi_dung_ga REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    trang_thai     VARCHAR(20)          NOT NULL CONSTRAINT df_nguoi_dung_trang_thai DEFAULT 'HOAT_DONG'
                                        CONSTRAINT ck_nguoi_dung_trang_thai CHECK (trang_thai IN ('HOAT_DONG', 'KHOA')),
    CONSTRAINT ck_nguoi_dung_a03_co_ga CHECK (vai_tro <> 'A03' OR ga_cong_tac_id IS NOT NULL)
);

CREATE UNIQUE INDEX uq_nguoi_dung_sdt   ON dbo.nguoi_dung(sdt)   WHERE sdt   IS NOT NULL;
CREATE UNIQUE INDEX uq_nguoi_dung_email ON dbo.nguoi_dung(email) WHERE email IS NOT NULL;

-- 19. Ca bán vé tại quầy (BR14: Filtered Unique Index bảo đảm mỗi nhân viên chỉ mở tối đa 1 ca DANG_MO)
CREATE TABLE dbo.ca_ban_ve (
    id            BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_ca_ban_ve PRIMARY KEY,
    nhan_vien_id  BIGINT               NOT NULL CONSTRAINT fk_ca_ban_ve_nhan_vien REFERENCES dbo.nguoi_dung(id) ON DELETE NO ACTION,
    ga_id         BIGINT               NOT NULL CONSTRAINT fk_ca_ban_ve_ga        REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    mo_ca_luc     DATETIMEOFFSET(0)    NOT NULL CONSTRAINT df_ca_ban_ve_mo_ca DEFAULT SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00'),
    dong_ca_luc   DATETIMEOFFSET(0)    NULL,
    tien_dau_ca   DECIMAL(18,0)        NOT NULL CONSTRAINT df_ca_ban_ve_tien_dau DEFAULT 0
                                       CONSTRAINT ck_ca_ban_ve_tien_dau CHECK (tien_dau_ca >= 0),
    tien_kiem_dem DECIMAL(18,0)        NULL CONSTRAINT ck_ca_ban_ve_tien_kiem CHECK (tien_kiem_dem IS NULL OR tien_kiem_dem >= 0),
    chenh_lech    DECIMAL(18,0)        NULL,
    trang_thai    VARCHAR(20)          NOT NULL CONSTRAINT df_ca_ban_ve_trang_thai DEFAULT 'DANG_MO'
                                       CONSTRAINT ck_ca_ban_ve_trang_thai CHECK (trang_thai IN ('DANG_MO', 'DA_DONG')),
    CONSTRAINT ck_ca_ban_ve_dong_sau_mo CHECK (dong_ca_luc IS NULL OR dong_ca_luc >= mo_ca_luc),
    CONSTRAINT ck_ca_ban_ve_trang_thai_dong CHECK (
        (trang_thai = 'DANG_MO' AND dong_ca_luc IS NULL AND tien_kiem_dem IS NULL AND chenh_lech IS NULL)
        OR
        (trang_thai = 'DA_DONG' AND dong_ca_luc IS NOT NULL AND tien_kiem_dem IS NOT NULL AND chenh_lech IS NOT NULL)
    )
);

CREATE UNIQUE INDEX uq_ca_ban_ve_dang_mo ON dbo.ca_ban_ve(nhan_vien_id) WHERE trang_thai = 'DANG_MO';

-- 20. Nhật ký kiểm toán Audit Log dạng JSON (BR15: kiểm tra tính hợp lệ bằng ISJSON)
CREATE TABLE dbo.lich_su_audit (
    id                 BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_lich_su_audit PRIMARY KEY,
    nguoi_thuc_hien_id BIGINT               NULL CONSTRAINT fk_audit_nguoi_dung REFERENCES dbo.nguoi_dung(id) ON DELETE NO ACTION,
    ten_bang           VARCHAR(100)         NOT NULL,
    ma_ban_ghi         NVARCHAR(100)        NOT NULL,
    hanh_dong          VARCHAR(20)          NOT NULL CONSTRAINT ck_audit_hanh_dong CHECK (hanh_dong IN ('INSERT', 'UPDATE', 'DELETE')),
    du_lieu_cu         NVARCHAR(MAX)        NULL CONSTRAINT ck_audit_json_cu  CHECK (du_lieu_cu  IS NULL OR ISJSON(du_lieu_cu)  = 1),
    du_lieu_moi        NVARCHAR(MAX)        NULL CONSTRAINT ck_audit_json_moi CHECK (du_lieu_moi IS NULL OR ISJSON(du_lieu_moi) = 1),
    thoi_gian          DATETIMEOFFSET(0)    NOT NULL CONSTRAINT df_audit_thoi_gian DEFAULT SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00')
);

-- === CỤM 4: ĐẶT VÉ, KHÓA ĐOẠN & HẬU MÃI (13 -> 17) ===

-- 13. Đơn đặt vé (BR04: giữ chỗ TTL 10 phút với trạng thái khởi tạo GIU_CHO)
CREATE TABLE dbo.don_dat_ve (
    id               BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_don_dat_ve PRIMARY KEY,
    ma_don           VARCHAR(30)          NOT NULL CONSTRAINT uq_don_dat_ve_ma UNIQUE,
    nguoi_dat_id     BIGINT               NULL CONSTRAINT fk_ddv_nguoi_dat REFERENCES dbo.nguoi_dung(id) ON DELETE NO ACTION,
    ca_ban_ve_id     BIGINT               NULL CONSTRAINT fk_ddv_ca_ban_ve REFERENCES dbo.ca_ban_ve(id) ON DELETE NO ACTION,
    ho_ten_nguoi_dat NVARCHAR(100)        NOT NULL,
    sdt_lien_he      VARCHAR(10)          NOT NULL CONSTRAINT ck_ddv_sdt
                     CHECK (sdt_lien_he LIKE '0[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'),
    email            NVARCHAR(150)        NULL,
    kenh_ban         VARCHAR(20)          NOT NULL CONSTRAINT ck_ddv_kenh_ban CHECK (kenh_ban IN ('ONLINE', 'TAI_QUAY')),
    tong_tien        DECIMAL(18,0)        NOT NULL CONSTRAINT df_ddv_tong_tien DEFAULT 0
                                          CONSTRAINT ck_ddv_tong_tien CHECK (tong_tien >= 0),
    het_han_luc      DATETIMEOFFSET(0)    NOT NULL,
    trang_thai       VARCHAR(20)          NOT NULL CONSTRAINT df_ddv_trang_thai DEFAULT 'GIU_CHO'
                     CONSTRAINT ck_ddv_trang_thai CHECK (trang_thai IN ('GIU_CHO', 'DA_THANH_TOAN', 'HET_HAN', 'DA_HUY')),
    tao_luc          DATETIMEOFFSET(0)    NOT NULL CONSTRAINT df_ddv_tao_luc DEFAULT SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00'),
    CONSTRAINT ck_ddv_het_han_sau_tao CHECK (het_han_luc > tao_luc),
    CONSTRAINT ck_ddv_kenh_nguon CHECK (
        (kenh_ban = 'ONLINE'   AND nguoi_dat_id IS NOT NULL)
        OR
        (kenh_ban = 'TAI_QUAY' AND ca_ban_ve_id IS NOT NULL)
    )
);

-- 14. Vé hành khách (BR01: 02 FK ghép 3 cột -> lich_trinh_ga; BR08: chụp cứng giá Snapshot;
CREATE TABLE dbo.ve (
    id               BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_ve PRIMARY KEY,
    ma_ve            VARCHAR(30)          NOT NULL CONSTRAINT uq_ve_ma UNIQUE,
    don_dat_ve_id    BIGINT               NOT NULL CONSTRAINT fk_ve_don_dat_ve REFERENCES dbo.don_dat_ve(id) ON DELETE NO ACTION,
    chuyen_tau_id    BIGINT               NOT NULL CONSTRAINT fk_ve_chuyen_tau REFERENCES dbo.chuyen_tau(id) ON DELETE NO ACTION,
    cho_ngoi_id      BIGINT               NULL CONSTRAINT fk_ve_cho_ngoi REFERENCES dbo.cho_ngoi(id) ON DELETE NO ACTION,
    ga_di_id         BIGINT               NOT NULL CONSTRAINT fk_ve_ga_di  REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    ga_den_id        BIGINT               NOT NULL CONSTRAINT fk_ve_ga_den REFERENCES dbo.ga_tau(id) ON DELETE NO ACTION,
    thu_tu_ga_di     INT                  NOT NULL,
    thu_tu_ga_den    INT                  NOT NULL,
    phien_ban_gia_id BIGINT               NOT NULL CONSTRAINT fk_ve_phien_ban_gia REFERENCES dbo.phien_ban_gia(id) ON DELETE NO ACTION,
    doi_tuong_id     BIGINT               NOT NULL CONSTRAINT fk_ve_doi_tuong REFERENCES dbo.doi_tuong_khach(id) ON DELETE NO ACTION,
    ho_ten_hk        NVARCHAR(100)        NOT NULL,
    loai_giay_to     VARCHAR(30)          NOT NULL CONSTRAINT ck_ve_loai_giay_to CHECK (loai_giay_to IN ('CCCD', 'HO_CHIEU', 'GIAY_KHAI_SINH', 'THE_SV')),
    so_giay_to       VARCHAR(30)          NULL,
    ngay_sinh_hk     DATE                 NULL,
    gia_goc          DECIMAL(18,0)        NOT NULL CONSTRAINT ck_ve_gia_goc CHECK (gia_goc >= 0),
    so_tien_giam     DECIMAL(18,0)        NOT NULL CONSTRAINT ck_ve_so_tien_giam CHECK (so_tien_giam >= 0),
    gia_ve           DECIMAL(18,0)        NOT NULL CONSTRAINT ck_ve_gia_ve CHECK (gia_ve >= 0),
    trang_thai       VARCHAR(20)          NOT NULL CONSTRAINT df_ve_trang_thai DEFAULT 'GIU_CHO'
                     CONSTRAINT ck_ve_trang_thai CHECK (trang_thai IN ('GIU_CHO', 'DA_XUAT', 'DA_SOAT', 'DA_HUY', 'DA_DOI', 'HET_HAN')),
    soat_ve_luc      DATETIMEOFFSET(0)    NULL,
    CONSTRAINT uq_ve_id_chuyen_cho UNIQUE (id, chuyen_tau_id, cho_ngoi_id),
    CONSTRAINT fk_ve_ltg_di  FOREIGN KEY (chuyen_tau_id, thu_tu_ga_di,  ga_di_id)
        REFERENCES dbo.lich_trinh_ga(chuyen_tau_id, thu_tu_dung, ga_id) ON DELETE NO ACTION,
    CONSTRAINT fk_ve_ltg_den FOREIGN KEY (chuyen_tau_id, thu_tu_ga_den, ga_den_id)
        REFERENCES dbo.lich_trinh_ga(chuyen_tau_id, thu_tu_dung, ga_id) ON DELETE NO ACTION,
    CONSTRAINT ck_ve_thu_tu_ga  CHECK (thu_tu_ga_di < thu_tu_ga_den),
    CONSTRAINT ck_ve_ga_khac    CHECK (ga_di_id <> ga_den_id),
    CONSTRAINT ck_ve_giam_le_goc CHECK (so_tien_giam <= gia_goc),
    CONSTRAINT ck_ve_gia_lam_tron CHECK (gia_ve = ROUND((gia_goc - so_tien_giam) / 1000.0, 0) * 1000)
);

-- 15. Khóa đoạn ghế đa chặng (BR02: PK(chuyen_tau_id, cho_ngoi_id, thu_tu_doan) chống trùng ghế trên các chặng giao nhau)
CREATE TABLE dbo.giu_cho_doan (
    chuyen_tau_id BIGINT            NOT NULL CONSTRAINT fk_gcd_chuyen_tau REFERENCES dbo.chuyen_tau(id) ON DELETE NO ACTION,
    cho_ngoi_id   BIGINT            NOT NULL CONSTRAINT fk_gcd_cho_ngoi   REFERENCES dbo.cho_ngoi(id) ON DELETE NO ACTION,
    thu_tu_doan   INT               NOT NULL CONSTRAINT ck_gcd_thu_tu_doan CHECK (thu_tu_doan >= 1),
    ve_id         BIGINT            NOT NULL,
    het_han_luc   DATETIMEOFFSET(0) NULL,
    CONSTRAINT pk_giu_cho_doan PRIMARY KEY (chuyen_tau_id, cho_ngoi_id, thu_tu_doan),
    CONSTRAINT fk_gcd_ve FOREIGN KEY (ve_id, chuyen_tau_id, cho_ngoi_id)
        REFERENCES dbo.ve(id, chuyen_tau_id, cho_ngoi_id) ON DELETE NO ACTION
);

-- 16. Chứng từ thanh toán (BR10: request_key UNIQUE chống gửi trùng; mỗi đơn chỉ có tối đa 01 chứng từ THANH_CONG
CREATE TABLE dbo.thanh_toan (
    id             BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_thanh_toan PRIMARY KEY,
    don_dat_ve_id  BIGINT               NOT NULL CONSTRAINT fk_tt_don_dat_ve REFERENCES dbo.don_dat_ve(id) ON DELETE NO ACTION,
    ca_ban_ve_id   BIGINT               NULL CONSTRAINT fk_tt_ca_ban_ve REFERENCES dbo.ca_ban_ve(id) ON DELETE NO ACTION,
    phuong_thuc    VARCHAR(30)          NOT NULL CONSTRAINT ck_tt_phuong_thuc CHECK (phuong_thuc IN ('TIEN_MAT', 'VIETQR', 'CHUYEN_KHOAN', 'THE_NGAN_HANG')),
    so_tien        DECIMAL(18,0)        NOT NULL CONSTRAINT ck_tt_so_tien CHECK (so_tien >= 0),
    request_key    VARCHAR(100)         NOT NULL CONSTRAINT uq_tt_request_key UNIQUE,
    trang_thai     VARCHAR(20)          NOT NULL CONSTRAINT df_tt_trang_thai DEFAULT 'THANH_CONG'
                                        CONSTRAINT ck_tt_trang_thai CHECK (trang_thai IN ('THANH_CONG', 'THAT_BAI', 'HOAN_TIEN')),
    thanh_toan_luc DATETIMEOFFSET(0)    NOT NULL CONSTRAINT df_tt_thanh_toan_luc DEFAULT SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00')
);

CREATE UNIQUE INDEX uq_thanh_toan_don_thanh_cong ON dbo.thanh_toan(don_dat_ve_id) WHERE trang_thai = 'THANH_CONG';

-- 17. Yêu cầu hoàn vé / đổi vé (BR13: tách bạch HOAN_VE dùng tien_hoan_tra vs DOI_VE dùng tien_chenh_lech +/-)
CREATE TABLE dbo.yeu_cau_hoan_doi (
    id                 BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT pk_yeu_cau_hoan_doi PRIMARY KEY,
    ve_cu_id           BIGINT               NOT NULL CONSTRAINT fk_ychd_ve_cu  REFERENCES dbo.ve(id) ON DELETE NO ACTION,
    ve_moi_id          BIGINT               NULL CONSTRAINT fk_ychd_ve_moi REFERENCES dbo.ve(id) ON DELETE NO ACTION,
    nhan_vien_duyet_id BIGINT               NULL CONSTRAINT fk_ychd_nhan_vien REFERENCES dbo.nguoi_dung(id) ON DELETE NO ACTION,
    ca_ban_ve_id       BIGINT               NULL CONSTRAINT fk_ychd_ca_ban_ve REFERENCES dbo.ca_ban_ve(id) ON DELETE NO ACTION,
    loai_yeu_cau       VARCHAR(20)          NOT NULL CONSTRAINT ck_ychd_loai CHECK (loai_yeu_cau IN ('HOAN_VE', 'DOI_VE')),
    trang_thai         VARCHAR(20)          NOT NULL CONSTRAINT df_ychd_trang_thai DEFAULT 'CHO_DUYET'
                                            CONSTRAINT ck_ychd_trang_thai CHECK (trang_thai IN ('CHO_DUYET', 'DA_DUYET', 'TU_CHOI')),
    ty_le_phi          DECIMAL(5,2)         NOT NULL CONSTRAINT ck_ychd_ty_le_phi CHECK (ty_le_phi BETWEEN 0 AND 100),
    phi_phat           DECIMAL(18,0)        NOT NULL CONSTRAINT ck_ychd_phi_phat CHECK (phi_phat >= 0),
    tien_hoan_tra      DECIMAL(18,0)        NOT NULL CONSTRAINT df_ychd_tien_hoan DEFAULT 0
                                            CONSTRAINT ck_ychd_tien_hoan CHECK (tien_hoan_tra >= 0),
    tien_chenh_lech    DECIMAL(18,0)        NOT NULL CONSTRAINT df_ychd_tien_chenh DEFAULT 0,
    ly_do              NVARCHAR(255)        NULL,
    thuc_hien_luc      DATETIMEOFFSET(0)    NOT NULL CONSTRAINT df_ychd_thuc_hien_luc DEFAULT SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00'),
    CONSTRAINT ck_ychd_tach_hach_toan CHECK (
        (loai_yeu_cau = 'HOAN_VE' AND ve_moi_id IS NULL AND tien_chenh_lech = 0)
        OR
        (loai_yeu_cau = 'DOI_VE'  AND ve_moi_id IS NOT NULL AND ve_moi_id <> ve_cu_id AND tien_hoan_tra = 0)
    )
);



CREATE INDEX ix_ve_don_dat_ve
ON dbo.ve(don_dat_ve_id);

CREATE INDEX ix_ve_chuyen_tau
ON dbo.ve(chuyen_tau_id);

CREATE INDEX ix_gcd_ve
ON dbo.giu_cho_doan(ve_id);
GO


CREATE UNIQUE INDEX uq_ychd_ve_cu_hieu_luc ON dbo.yeu_cau_hoan_doi(ve_cu_id) WHERE trang_thai <> 'TU_CHOI';
GO
