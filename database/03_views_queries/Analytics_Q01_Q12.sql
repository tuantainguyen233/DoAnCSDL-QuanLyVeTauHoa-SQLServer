
-- 04_Analytics_Q01_Q12.sql : Bộ 12 truy vấn phân tích, xây trên các View của 03_View_BaoCao.sql
--   Q01–Q05  Doanh thu              
--   Q06–Q08  Tỷ lệ lấp đầy từng đoạn 
--   Q09–Q12  Khách hàng / vận hành / kiểm toán


USE quan_ly_ve_tau_hoa;
GO
SET NOCOUNT ON;
GO

-- ============================================================================
-- Q01. Doanh thu 30 ngày gần nhất theo ngày + trung bình trượt 7 ngày
-- Nguồn: vw_doanh_thu_theo_ngay
-- ============================================================================
SELECT TOP (30)
    ngay, so_giao_dich, thu_online, thu_tai_quay, tong_thu, tong_hoan,
    doanh_thu_thuan,
    AVG(doanh_thu_thuan) OVER (ORDER BY ngay ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS tb_truot_7_ngay
FROM dbo.vw_doanh_thu_theo_ngay
ORDER BY ngay DESC;
GO

-- ============================================================================
-- Q02. Doanh thu theo THÁNG và KÊNH BÁN (ONLINE / TAI_QUAY)
-- Lọc/nhóm trực tiếp trên thanh_toan_luc (cột gốc) để tận dụng ix_thanh_toan_luc
-- ============================================================================
SELECT
    YEAR(tt.thanh_toan_luc)  AS nam,
    MONTH(tt.thanh_toan_luc) AS thang,
    d.kenh_ban,
    COUNT(*)                 AS so_giao_dich,
    SUM(tt.so_tien)          AS doanh_thu
FROM dbo.thanh_toan tt
JOIN dbo.don_dat_ve d ON d.id = tt.don_dat_ve_id
WHERE tt.trang_thai = 'THANH_CONG'
GROUP BY YEAR(tt.thanh_toan_luc), MONTH(tt.thanh_toan_luc), d.kenh_ban
ORDER BY nam, thang, d.kenh_ban;
GO

-- ============================================================================
-- Q03. Cơ cấu doanh thu theo PHƯƠNG THỨC THANH TOÁN (kèm tỷ trọng %)
-- ============================================================================
SELECT
    phuong_thuc,
    COUNT(*)        AS so_giao_dich,
    SUM(so_tien)    AS doanh_thu,
    CAST(100.0 * SUM(so_tien) / NULLIF(SUM(SUM(so_tien)) OVER (), 0) AS DECIMAL(5,2)) AS ty_trong_pct
FROM dbo.thanh_toan
WHERE trang_thai = 'THANH_CONG'
GROUP BY phuong_thuc
ORDER BY doanh_thu DESC;
GO

-- ============================================================================
-- Q04. Top 10 chuyến tàu có doanh thu vé cao nhất (kèm giá vé trung bình)
-- Nguồn: vw_doanh_thu_theo_chuyen
-- ============================================================================
SELECT TOP (10)
    RANK() OVER (ORDER BY doanh_thu_ve DESC) AS hang,
    mac_tau, ma_tuyen, ngay_khoi_hanh, ve_da_ban, doanh_thu_ve,
    CAST(doanh_thu_ve * 1.0 / NULLIF(ve_da_ban, 0) AS DECIMAL(18,0)) AS gia_ve_tb
FROM dbo.vw_doanh_thu_theo_chuyen
WHERE ve_da_ban > 0
ORDER BY doanh_thu_ve DESC;
GO

-- ============================================================================
-- Q05. Doanh thu & số vé theo TUYẾN x HẠNG CHỖ (có dòng tổng bằng ROLLUP)
-- Nguồn: vw_chi_tiet_ve (chỉ vé đã xuất / đã soát)
-- ============================================================================
SELECT
    ISNULL(ma_tuyen, N'== TỔNG ==') AS ma_tuyen,
    ISNULL(ma_hang,  N'-')          AS ma_hang,
    COUNT(*)                        AS so_ve,
    SUM(gia_ve)                     AS doanh_thu,
    CAST(AVG(gia_ve * 1.0) AS DECIMAL(18,0)) AS gia_ve_tb
FROM dbo.vw_chi_tiet_ve
WHERE trang_thai_ve IN ('DA_XUAT', 'DA_SOAT')
GROUP BY ROLLUP (ma_tuyen, ma_hang)
ORDER BY GROUPING(ma_tuyen), ma_tuyen, GROUPING(ma_hang), ma_hang;
GO

-- ============================================================================
-- Q06. TỶ LỆ LẤP ĐẦY TỪNG ĐOẠN của một chuyến (đổi @mac_tau để xem chuyến khác)
-- Nguồn: vw_lap_day_theo_doan. Dữ liệu mẫu gốc: SE1 ; dữ liệu lớn: PF01
-- ============================================================================
DECLARE @mac_tau VARCHAR(20) = 'SE1';

SELECT
    mac_tau, ngay_khoi_hanh, thu_tu_doan,
    ma_ga_dau_doan + N' → ' + ma_ga_cuoi_doan AS doan,
    so_km_doan, tong_cho, cho_da_khoa, cho_con_trong, ty_le_lap_day
FROM dbo.vw_lap_day_theo_doan
WHERE mac_tau = @mac_tau
ORDER BY ngay_khoi_hanh, thu_tu_doan;
GO

-- ============================================================================
-- Q07. ĐOẠN "NÚT THẮT" (lấp đầy cao nhất) của MỖI chuyến
-- ============================================================================
WITH xep_hang AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY chuyen_tau_id
                              ORDER BY ty_le_lap_day DESC, thu_tu_doan) AS rn
    FROM dbo.vw_lap_day_theo_doan
)
SELECT mac_tau, ngay_khoi_hanh,
       ma_ga_dau_doan + N' → ' + ma_ga_cuoi_doan AS doan_dong_nhat,
       cho_da_khoa, tong_cho, ty_le_lap_day
FROM xep_hang
WHERE rn = 1
ORDER BY ty_le_lap_day DESC, ngay_khoi_hanh, mac_tau;
GO

-- ============================================================================
-- Q08. Xếp hạng chuyến theo TỶ LỆ LẤP ĐẦY TRUNG BÌNH
--   ty_le_tb_cho : tổng (chỗ-đoạn đã khóa) / tổng (chỗ-đoạn khả dụng)
--   ty_le_tb_km  : như trên nhưng có trọng số theo chiều dài đoạn (sát thực tế doanh thu hơn)
-- ============================================================================
SELECT
    RANK() OVER (ORDER BY SUM(cho_da_khoa * 1.0) / NULLIF(SUM(tong_cho), 0) DESC) AS hang,
    mac_tau, ngay_khoi_hanh,
    CAST(100.0 * SUM(cho_da_khoa) / NULLIF(SUM(tong_cho), 0) AS DECIMAL(5,2))                       AS ty_le_tb_cho,
    CAST(100.0 * SUM(cho_da_khoa * so_km_doan) / NULLIF(SUM(tong_cho * so_km_doan), 0) AS DECIMAL(5,2)) AS ty_le_tb_km,
    MAX(ty_le_lap_day) AS ty_le_cao_nhat,
    MIN(ty_le_lap_day) AS ty_le_thap_nhat
FROM dbo.vw_lap_day_theo_doan
GROUP BY chuyen_tau_id, mac_tau, ngay_khoi_hanh
ORDER BY hang, ngay_khoi_hanh;
GO

-- ============================================================================
-- Q09. Cơ cấu vé theo ĐỐI TƯỢNG KHÁCH: số vé, tổng giảm giá, doanh thu, tỷ lệ %
-- ============================================================================
SELECT
    ma_doi_tuong,
    COUNT(*)           AS so_ve,
    SUM(gia_goc)       AS tong_gia_goc,
    SUM(so_tien_giam)  AS tong_giam_gia,
    SUM(gia_ve)        AS doanh_thu,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2)) AS ty_le_ve_pct
FROM dbo.vw_chi_tiet_ve
WHERE trang_thai_ve IN ('DA_XUAT', 'DA_SOAT')
GROUP BY ma_doi_tuong
ORDER BY so_ve DESC;
GO

-- ============================================================================
-- Q10. Chuyến có TỶ LỆ HỦY / ĐỔI / HẾT HẠN cao (chỉ chuyến có từ 1 vé trở lên)
-- ============================================================================
SELECT
    mac_tau, ngay_khoi_hanh, tong_ve, ve_da_ban, ve_giu_cho, ve_huy_doi_het_han,
    CAST(100.0 * ve_huy_doi_het_han / NULLIF(tong_ve, 0) AS DECIMAL(5,2)) AS ty_le_huy_pct
FROM dbo.vw_doanh_thu_theo_chuyen
WHERE tong_ve > 0
ORDER BY ty_le_huy_pct DESC, tong_ve DESC;
GO

-- ============================================================================
-- Q11. Đối soát CA BÁN VÉ: ca nào lệch tiền (kiểm đếm so với dự kiến)
-- Nguồn: vw_doi_soat_ca (giả định hoàn vé chi bằng tiền mặt - xem ghi chú view)
-- ============================================================================
SELECT
    ca_ban_ve_id, nhan_vien, ma_ga, mo_ca_luc, dong_ca_luc, trang_thai,
    tien_dau_ca, thu_tien_mat, tien_hoan, tien_mat_du_kien, tien_kiem_dem,
    tien_kiem_dem - tien_mat_du_kien AS lech_tinh_lai,
    chenh_lech                        AS lech_da_ghi
FROM dbo.vw_doi_soat_ca
ORDER BY mo_ca_luc DESC;
GO

-- ============================================================================
-- Q12. Kiểm toán: hoạt động Audit Log theo bảng / hành động / người thực hiện,
--      kèm trích xuất trường từ JSON (JSON_VALUE) cho các yêu cầu hoàn/đổi vé.
-- ============================================================================
-- 12a. Tổng hợp
SELECT ten_bang, hanh_dong, ISNULL(nguoi_thuc_hien, N'(hệ thống)') AS nguoi_thuc_hien,
       COUNT(*) AS so_lan, MIN(thoi_gian) AS lan_dau, MAX(thoi_gian) AS lan_cuoi
FROM dbo.vw_audit_log
GROUP BY ten_bang, hanh_dong, nguoi_thuc_hien
ORDER BY so_lan DESC, ten_bang;

-- 12b. Chi tiết hoàn/đổi vé đọc từ JSON
SELECT id, thoi_gian, nguoi_thuc_hien, hanh_dong,
       JSON_VALUE(du_lieu_moi, '$.loai_yeu_cau')                          AS loai_yeu_cau,
       CAST(JSON_VALUE(du_lieu_moi, '$.phi_phat')      AS DECIMAL(18,0))  AS phi_phat,
       CAST(JSON_VALUE(du_lieu_moi, '$.tien_hoan_tra') AS DECIMAL(18,0))  AS tien_hoan_tra
FROM dbo.vw_audit_log
WHERE ten_bang = 'yeu_cau_hoan_doi'
ORDER BY thoi_gian DESC;
GO

-- ============================================================================
-- GHI CHÚ ĐO HIỆU NĂNG CHO BÁO CÁO
-- Khi cần chụp Logical Reads cho một truy vấn Qxx: bật Ctrl+M (Actual Execution Plan) và
--   SET STATISTICS IO ON; <chạy Qxx>; SET STATISTICS IO OFF;
-- Nên đo trên dữ liệu lớn (05_Index_Tuning.sql), trước và sau khi tạo Index.
-- ============================================================================