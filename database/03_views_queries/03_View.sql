
USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- ============================================================================
-- VIEW 1: vw_chi_tiet_ve
-- Vé "phẳng hóa": gom đơn, chuyến, ga đi/đến, hạng, toa, chỗ, đối tượng vào 1 dòng.
-- Cố ý KHÔNG xuất so_giay_to / ngay_sinh_hk (dữ liệu cá nhân) để role báo cáo không thấy.
-- ============================================================================
CREATE OR ALTER VIEW dbo.vw_chi_tiet_ve
AS
SELECT
    v.id               AS ve_id,
    v.ma_ve,
    d.ma_don,
    d.kenh_ban,
    d.trang_thai       AS trang_thai_don,
    ct.id              AS chuyen_tau_id,
    ct.mac_tau,
    ct.ngay_khoi_hanh,
    td.ma_tuyen,
    gdi.ma_ga          AS ma_ga_di,
    gdi.ten_ga         AS ten_ga_di,
    gden.ma_ga         AS ma_ga_den,
    gden.ten_ga        AS ten_ga_den,
    v.thu_tu_ga_di,
    v.thu_tu_ga_den,
    hc.ma_hang,
    tx.ma_toa,
    cn.so_cho,
    cn.tang_giuong,
    dt.ma_doi_tuong,
    v.ho_ten_hk,
    v.gia_goc,
    v.so_tien_giam,
    v.gia_ve,
    v.trang_thai       AS trang_thai_ve,
    v.soat_ve_luc
FROM dbo.ve v
JOIN dbo.don_dat_ve        d    ON d.id    = v.don_dat_ve_id
JOIN dbo.chuyen_tau        ct   ON ct.id   = v.chuyen_tau_id
JOIN dbo.tuyen_duong_sat   td   ON td.id   = ct.tuyen_id
JOIN dbo.ga_tau            gdi  ON gdi.id  = v.ga_di_id
JOIN dbo.ga_tau            gden ON gden.id = v.ga_den_id
JOIN dbo.phien_ban_gia     pb   ON pb.id   = v.phien_ban_gia_id
JOIN dbo.hang_cho          hc   ON hc.id   = pb.hang_cho_id
JOIN dbo.doi_tuong_khach   dt   ON dt.id   = v.doi_tuong_id
LEFT JOIN dbo.cho_ngoi     cn   ON cn.id   = v.cho_ngoi_id      -- trẻ em < 6: NULL (BR09)
LEFT JOIN dbo.toa_xe       tx   ON tx.id   = cn.toa_xe_id;
GO

-- ============================================================================
-- VIEW 2: vw_doanh_thu_theo_ngay
-- Doanh thu theo ngày: thu (online / tại quầy), tiền hoàn, phí phạt, doanh thu thuần.
-- Hai nhánh (thu, hoàn) được gom riêng theo ngày rồi FULL JOIN để tránh nhân đôi dòng.
-- Quy ước: chỉ tính thanh_toan THANH_CONG; chỉ tính hoàn loại HOAN_VE.
-- ============================================================================
CREATE OR ALTER VIEW dbo.vw_doanh_thu_theo_ngay
AS
WITH thu AS (
    SELECT
        CAST(tt.thanh_toan_luc AS DATE)                                          AS ngay,
        COUNT(*)                                                                 AS so_giao_dich,
        SUM(tt.so_tien)                                                          AS tong_thu,
        SUM(CASE WHEN d.kenh_ban = 'ONLINE'   THEN tt.so_tien ELSE 0 END)       AS thu_online,
        SUM(CASE WHEN d.kenh_ban = 'TAI_QUAY' THEN tt.so_tien ELSE 0 END)       AS thu_tai_quay
    FROM dbo.thanh_toan tt
    JOIN dbo.don_dat_ve d ON d.id = tt.don_dat_ve_id
    WHERE tt.trang_thai = 'THANH_CONG'
    GROUP BY CAST(tt.thanh_toan_luc AS DATE)
),
hoan AS (
    SELECT
        CAST(y.thuc_hien_luc AS DATE) AS ngay,
        SUM(y.tien_hoan_tra)          AS tong_hoan,
        SUM(y.phi_phat)               AS tong_phi_phat
    FROM dbo.yeu_cau_hoan_doi y
    WHERE y.loai_yeu_cau = 'HOAN_VE'
      AND y.trang_thai   = 'DA_DUYET'
    GROUP BY CAST(y.thuc_hien_luc AS DATE)
)
SELECT
    COALESCE(t.ngay, h.ngay)                                  AS ngay,
    ISNULL(t.so_giao_dich, 0)                                 AS so_giao_dich,
    ISNULL(t.thu_online, 0)                                   AS thu_online,
    ISNULL(t.thu_tai_quay, 0)                                 AS thu_tai_quay,
    ISNULL(t.tong_thu, 0)                                     AS tong_thu,
    ISNULL(h.tong_hoan, 0)                                    AS tong_hoan,
    ISNULL(h.tong_phi_phat, 0)                                AS tong_phi_phat,
    ISNULL(t.tong_thu, 0) - ISNULL(h.tong_hoan, 0)            AS doanh_thu_thuan
FROM thu t
FULL OUTER JOIN hoan h ON h.ngay = t.ngay;
GO

-- ============================================================================
-- VIEW 3: vw_doanh_thu_theo_chuyen
-- Doanh thu theo chuyến: đếm vé theo trạng thái, doanh thu = vé DA_XUAT + DA_SOAT.
-- LEFT JOIN để chuyến chưa bán vé nào vẫn hiện (doanh thu 0).
-- ============================================================================
CREATE OR ALTER VIEW dbo.vw_doanh_thu_theo_chuyen
AS
SELECT
    ct.id            AS chuyen_tau_id,
    ct.mac_tau,
    td.ma_tuyen,
    ct.ngay_khoi_hanh,
    ct.trang_thai    AS trang_thai_chuyen,
    COUNT(v.id)                                                                  AS tong_ve,
    SUM(CASE WHEN v.trang_thai = 'GIU_CHO'            THEN 1 ELSE 0 END)        AS ve_giu_cho,
    SUM(CASE WHEN v.trang_thai IN ('DA_XUAT','DA_SOAT') THEN 1 ELSE 0 END)      AS ve_da_ban,
    SUM(CASE WHEN v.trang_thai = 'DA_SOAT'            THEN 1 ELSE 0 END)        AS ve_da_soat,
    SUM(CASE WHEN v.trang_thai IN ('DA_HUY','DA_DOI','HET_HAN') THEN 1 ELSE 0 END) AS ve_huy_doi_het_han,
    ISNULL(SUM(CASE WHEN v.trang_thai IN ('DA_XUAT','DA_SOAT') THEN v.gia_ve END), 0) AS doanh_thu_ve
FROM dbo.chuyen_tau ct
JOIN dbo.tuyen_duong_sat td ON td.id = ct.tuyen_id
LEFT JOIN dbo.ve v          ON v.chuyen_tau_id = ct.id
GROUP BY ct.id, ct.mac_tau, td.ma_tuyen, ct.ngay_khoi_hanh, ct.trang_thai;
GO

-- ============================================================================
-- VIEW 4: vw_lap_day_theo_doan
-- Tỷ lệ lấp đầy TỪNG ĐOẠN (ga i -> ga i+1) của từng chuyến.
--   tổng chỗ  = chỗ HOAT_DONG thuộc toa HOAT_DONG đã ghép vào chuyến
--   chỗ đã khóa = số dòng giu_cho_doan của đoạn đó còn hiệu lực
--                 (het_han_luc IS NULL = đã bán; còn hạn TTL = đang giữ chỗ)
-- Dòng giu_cho_doan quá hạn (chưa được Lazy Cleanup) KHÔNG bị tính là đã khóa.
-- Truy cập giu_cho_doan theo (chuyen_tau_id, thu_tu_doan) nên đi theo PK -> Index Seek.
-- ============================================================================
CREATE OR ALTER VIEW dbo.vw_lap_day_theo_doan
AS
WITH tong_cho AS (
    SELECT ctx.chuyen_tau_id, COUNT(cn.id) AS tong_cho
    FROM dbo.chuyen_tau_toa_xe ctx
    JOIN dbo.toa_xe   tx ON tx.id = ctx.toa_xe_id AND tx.trang_thai = 'HOAT_DONG'
    JOIN dbo.cho_ngoi cn ON cn.toa_xe_id = tx.id  AND cn.trang_thai = 'HOAT_DONG'
    GROUP BY ctx.chuyen_tau_id
),
da_khoa AS (
    SELECT g.chuyen_tau_id, g.thu_tu_doan, COUNT(*) AS cho_da_khoa
    FROM dbo.giu_cho_doan g
    WHERE g.het_han_luc IS NULL
       OR g.het_han_luc > SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00')
    GROUP BY g.chuyen_tau_id, g.thu_tu_doan
)
SELECT
    ct.id                  AS chuyen_tau_id,
    ct.mac_tau,
    ct.ngay_khoi_hanh,
    a.thu_tu_dung          AS thu_tu_doan,
    ga.ma_ga               AS ma_ga_dau_doan,
    gb.ma_ga               AS ma_ga_cuoi_doan,
    b.km_tich_luy - a.km_tich_luy AS so_km_doan,
    tc.tong_cho,
    ISNULL(dk.cho_da_khoa, 0)     AS cho_da_khoa,
    tc.tong_cho - ISNULL(dk.cho_da_khoa, 0) AS cho_con_trong,
    CAST(100.0 * ISNULL(dk.cho_da_khoa, 0) / NULLIF(tc.tong_cho, 0) AS DECIMAL(5,2)) AS ty_le_lap_day
FROM dbo.chuyen_tau ct
JOIN dbo.lich_trinh_ga a ON a.chuyen_tau_id = ct.id
JOIN dbo.lich_trinh_ga b ON b.chuyen_tau_id = ct.id AND b.thu_tu_dung = a.thu_tu_dung + 1
JOIN dbo.ga_tau ga       ON ga.id = a.ga_id
JOIN dbo.ga_tau gb       ON gb.id = b.ga_id
JOIN tong_cho   tc       ON tc.chuyen_tau_id = ct.id
LEFT JOIN da_khoa dk     ON dk.chuyen_tau_id = ct.id AND dk.thu_tu_doan = a.thu_tu_dung;
GO

-- ============================================================================
-- VIEW 5: vw_doi_soat_ca
-- Đối soát ca bán vé khớp mục 4.2 SQL_CONTRACT.md:
--   tien_mat_du_kien = tien_dau_ca + thu_tien_mat - tien_hoan + tien_chenh_lech_doi
-- Chỉ TIEN_MAT + THANH_CONG mới vào két; yêu cầu hoàn/đổi chỉ tính bản ghi DA_DUYET.
-- ============================================================================
CREATE OR ALTER VIEW dbo.vw_doi_soat_ca
AS
SELECT
    c.id                                AS ca_ban_ve_id,
    nd.ho_ten                           AS nhan_vien,
    g.ma_ga,
    c.mo_ca_luc,
    c.dong_ca_luc,
    c.trang_thai,
    c.tien_dau_ca,
    ISNULL(tm.thu_tien_mat, 0)          AS thu_tien_mat,
    ISNULL(tk.thu_khac, 0)              AS thu_khac_khong_vao_ket,
    ISNULL(h.tien_hoan, 0)              AS tien_hoan,
    ISNULL(doi.tien_chenh_lech_doi, 0)  AS tien_chenh_lech_doi,
    c.tien_dau_ca
        + ISNULL(tm.thu_tien_mat, 0)
        - ISNULL(h.tien_hoan, 0)
        + ISNULL(doi.tien_chenh_lech_doi, 0) AS tien_mat_du_kien,
    c.tien_kiem_dem,
    c.chenh_lech
FROM dbo.ca_ban_ve c
JOIN dbo.nguoi_dung nd ON nd.id = c.nhan_vien_id
JOIN dbo.ga_tau     g  ON g.id  = c.ga_id
OUTER APPLY (
    SELECT SUM(t.so_tien) AS thu_tien_mat
    FROM dbo.thanh_toan t
    WHERE t.ca_ban_ve_id = c.id
      AND t.phuong_thuc  = 'TIEN_MAT'
      AND t.trang_thai   = 'THANH_CONG'
) tm
OUTER APPLY (
    SELECT SUM(t.so_tien) AS thu_khac
    FROM dbo.thanh_toan t
    WHERE t.ca_ban_ve_id = c.id
      AND t.phuong_thuc <> 'TIEN_MAT'
      AND t.trang_thai   = 'THANH_CONG'
) tk
OUTER APPLY (
    SELECT SUM(y.tien_hoan_tra) AS tien_hoan
    FROM dbo.yeu_cau_hoan_doi y
    WHERE y.ca_ban_ve_id = c.id
      AND y.loai_yeu_cau = 'HOAN_VE'
      AND y.trang_thai   = 'DA_DUYET'
) h
OUTER APPLY (
    SELECT SUM(y.tien_chenh_lech) AS tien_chenh_lech_doi
    FROM dbo.yeu_cau_hoan_doi y
    WHERE y.ca_ban_ve_id = c.id
      AND y.loai_yeu_cau = 'DOI_VE'
      AND y.trang_thai   = 'DA_DUYET'
) doi;
GO

-- ============================================================================
-- VIEW 6: vw_ve_giu_cho_qua_han
-- Danh sách vé GIU_CHO đã quá TTL nhưng chưa dọn (phục vụ Lazy Cleanup / kiểm tra
-- trigger & sp_giai_phong_het_han).
-- ============================================================================
CREATE OR ALTER VIEW dbo.vw_ve_giu_cho_qua_han
AS
SELECT
    v.id AS ve_id, v.ma_ve, d.ma_don, d.het_han_luc,
    DATEDIFF(MINUTE, d.het_han_luc, SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00')) AS so_phut_qua_han,
    v.chuyen_tau_id, v.cho_ngoi_id
FROM dbo.ve v
JOIN dbo.don_dat_ve d ON d.id = v.don_dat_ve_id
WHERE v.trang_thai = 'GIU_CHO'
  AND d.het_han_luc <= SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');
GO

-- ============================================================================
-- VIEW 7: vw_audit_log
-- Audit Log kèm người thực hiện; tách vài trường hay dùng từ JSON để lọc nhanh.
-- ============================================================================
CREATE OR ALTER VIEW dbo.vw_audit_log
AS
SELECT
    a.id, a.thoi_gian, a.ten_bang, a.ma_ban_ghi, a.hanh_dong,
    nd.ten_dang_nhap AS nguoi_thuc_hien,
    nd.vai_tro,
    a.du_lieu_cu,
    a.du_lieu_moi
FROM dbo.lich_su_audit a
LEFT JOIN dbo.nguoi_dung nd ON nd.id = a.nguoi_thuc_hien_id;
GO

-- ============================================================================
-- KIỂM CHỨNG NHANH (chạy sau khi tạo view)
-- ============================================================================
SELECT * FROM dbo.vw_chi_tiet_ve ORDER BY ma_ve;
SELECT * FROM dbo.vw_doanh_thu_theo_ngay ORDER BY ngay;
SELECT * FROM dbo.vw_doanh_thu_theo_chuyen ORDER BY mac_tau;
SELECT * FROM dbo.vw_lap_day_theo_doan WHERE mac_tau = 'SE1' ORDER BY thu_tu_doan;
SELECT * FROM dbo.vw_doi_soat_ca;
SELECT * FROM dbo.vw_ve_giu_cho_qua_han;
SELECT * FROM dbo.vw_audit_log;
GO