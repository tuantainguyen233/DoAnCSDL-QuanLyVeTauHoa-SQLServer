-- Stored Procedure: dbo.sp_tim_cho_trong
-- Mô tả: Tra cứu sơ đồ chỗ ngồi động theo chặng và tính giá tạm tính người lớn.

USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_tim_cho_trong
    @chuyen_tau_id BIGINT,
    @ga_di_id      BIGINT,
    @ga_den_id     BIGINT,
    @hang_cho_id   BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @tuyen_id       BIGINT;
    DECLARE @ngay_khoi_hanh DATE;
    DECLARE @thu_tu_ga_di   INT;
    DECLARE @thu_tu_ga_den  INT;
    DECLARE @km_di          INT;
    DECLARE @km_den         INT;
    DECLARE @so_km          INT;
    DECLARE @now            DATETIMEOFFSET(0);

    -- 1. Kiểm tra chuyến tàu & lịch trình chặng
    SELECT
        @tuyen_id       = ct.tuyen_id,
        @ngay_khoi_hanh = ct.ngay_khoi_hanh
    FROM dbo.chuyen_tau AS ct
    WHERE ct.id = @chuyen_tau_id;

    IF @tuyen_id IS NULL
    BEGIN
        THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy chuyến tàu theo mã chuyến đã cung cấp.', 1;
    END;

    SELECT
        @thu_tu_ga_di = ltg.thu_tu_dung,
        @km_di        = ltg.km_tich_luy
    FROM dbo.lich_trinh_ga AS ltg
    WHERE ltg.chuyen_tau_id = @chuyen_tau_id
      AND ltg.ga_id         = @ga_di_id;

    SELECT
        @thu_tu_ga_den = ltg.thu_tu_dung,
        @km_den        = ltg.km_tich_luy
    FROM dbo.lich_trinh_ga AS ltg
    WHERE ltg.chuyen_tau_id = @chuyen_tau_id
      AND ltg.ga_id         = @ga_den_id;

    IF @thu_tu_ga_di IS NULL
       OR @thu_tu_ga_den IS NULL
       OR @thu_tu_ga_di >= @thu_tu_ga_den
    BEGIN
        THROW 50010, N'[ERR_CHANG_KHONG_HOP_LE] Cặp ga đi và ga đến không thuộc lịch trình chuyến hoặc sai thứ tự chặng.', 1;
    END;

    -- 2. Xác định thời điểm hiện tại & cự ly chặng
    SET @now   = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');
    SET @so_km = @km_den - @km_di;

    -- 3. Trả kết quả sơ đồ chỗ ngồi & giá tạm tính
    SELECT
        cttx.chuyen_tau_id,
        cttx.so_thu_tu_toa,
        tx.id                AS toa_xe_id,
        tx.ma_toa,
        tx.ten_toa,
        hc.id                AS hang_cho_id,
        hc.ma_hang,
        hc.ten_hang,
        cn.id                AS cho_ngoi_id,
        cn.so_cho,
        cn.so_khoang,
        cn.tang_giuong,
        cn.he_so_tang,
        @so_km               AS so_km,
        CAST(
            ROUND(
                ROUND(CAST(@so_km AS DECIMAL(18,0)) * pbg.don_gia_km * cn.he_so_tang, 0),
                -3
            ) AS DECIMAL(18,0)
        )                    AS gia_tam_tinh_nguoi_lon,
        CAST(
            CASE
                WHEN tx.trang_thai = 'BAO_TRI' OR cn.trang_thai = 'BAO_TRI'
                    THEN 'BAO_TRI'
                WHEN EXISTS (
                    SELECT 1
                    FROM dbo.giu_cho_doan AS gcd
                    WHERE gcd.chuyen_tau_id = cttx.chuyen_tau_id
                      AND gcd.cho_ngoi_id   = cn.id
                      AND gcd.thu_tu_doan BETWEEN @thu_tu_ga_di AND (@thu_tu_ga_den - 1)
                      AND gcd.het_han_luc IS NULL
                )
                    THEN 'DA_BAN'
                WHEN EXISTS (
                    SELECT 1
                    FROM dbo.giu_cho_doan AS gcd
                    WHERE gcd.chuyen_tau_id = cttx.chuyen_tau_id
                      AND gcd.cho_ngoi_id   = cn.id
                      AND gcd.thu_tu_doan BETWEEN @thu_tu_ga_di AND (@thu_tu_ga_den - 1)
                      AND gcd.het_han_luc >= @now
                )
                    THEN 'DA_GIU'
                ELSE 'TRONG'
            END AS VARCHAR(20)
        )                    AS trang_thai_cho
    FROM dbo.chuyen_tau_toa_xe  AS cttx
    JOIN dbo.toa_xe             AS tx  ON tx.id        = cttx.toa_xe_id
    JOIN dbo.hang_cho           AS hc  ON hc.id        = tx.hang_cho_id
    JOIN dbo.cho_ngoi           AS cn  ON cn.toa_xe_id = tx.id
    LEFT JOIN dbo.phien_ban_gia AS pbg ON pbg.tuyen_id    = @tuyen_id
                                      AND pbg.hang_cho_id = tx.hang_cho_id
                                      AND pbg.trang_thai  = 'HOAT_DONG'
                                      AND @ngay_khoi_hanh >= pbg.tu_ngay
                                      AND (pbg.den_ngay IS NULL OR @ngay_khoi_hanh < pbg.den_ngay)
    WHERE cttx.chuyen_tau_id = @chuyen_tau_id
      AND (@hang_cho_id IS NULL OR tx.hang_cho_id = @hang_cho_id)
    ORDER BY cttx.so_thu_tu_toa ASC, cn.id ASC;
END;
GO