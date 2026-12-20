-- ============================================================================
-- Đóng góp truy vấn phân tích (Phần 5 - Backend API)
-- CSDL: quan_ly_ve_tau_hoa (SQL Server 2022)
-- ============================================================================
USE quan_ly_ve_tau_hoa;
GO

-- Q01: Doanh thu ròng theo tuyến và xếp hạng tuyến có doanh thu cao nhất (CTE + RANK)
WITH DoanhThuTuyen AS (
    SELECT
        t.ma_tuyen,
        t.ten_tuyen,
        SUM(tt.so_tien) AS tong_thu_ban_ve,
        ISNULL(SUM(yc.tien_chenh_lech), 0) AS tong_chenh_lech_doi_ve,
        ISNULL(SUM(yc.tien_hoan_tra), 0) AS tong_tien_hoan,
        SUM(tt.so_tien) + ISNULL(SUM(yc.tien_chenh_lech), 0) - ISNULL(SUM(yc.tien_hoan_tra), 0) AS doanh_thu_rong
    FROM dbo.thanh_toan tt
    JOIN dbo.don_dat_ve d ON d.id = tt.don_dat_ve_id
    JOIN dbo.ve v ON v.don_dat_ve_id = d.id
    JOIN dbo.chuyen_tau ct ON ct.id = v.chuyen_tau_id
    JOIN dbo.tuyen_duong_sat t ON t.id = ct.tuyen_id
    LEFT JOIN dbo.yeu_cau_hoan_doi yc ON yc.ve_cu_id = v.id
    WHERE tt.trang_thai = 'THANH_CONG'
    GROUP BY t.ma_tuyen, t.ten_tuyen
)
SELECT
    RANK() OVER (ORDER BY doanh_thu_rong DESC) AS xep_hang,
    ma_tuyen, ten_tuyen,
    tong_thu_ban_ve, tong_chenh_lech_doi_ve, tong_tien_hoan, doanh_thu_rong
FROM DoanhThuTuyen;
GO

-- Q02: Lũy kế doanh thu theo từng phương thức thanh toán theo ngày (Window SUM OVER)
SELECT
    CAST(tt.thanh_toan_luc AS DATE) AS ngay_thanh_toan,
    tt.phuong_thuc,
    COUNT(*) AS so_giao_dich,
    SUM(tt.so_tien) AS doanh_thu_ngay,
    SUM(SUM(tt.so_tien)) OVER (
        PARTITION BY tt.phuong_thuc
        ORDER BY CAST(tt.thanh_toan_luc AS DATE)
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS luy_ke_doanh_thu
FROM dbo.thanh_toan tt
WHERE tt.trang_thai = 'THANH_CONG'
GROUP BY CAST(tt.thanh_toan_luc AS DATE), tt.phuong_thuc
ORDER BY ngay_thanh_toan, tt.phuong_thuc;
GO
