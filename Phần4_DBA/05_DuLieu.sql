
-- 05_Index_Tuning.sql : Sinh dữ liệu lớn (>= 200.000 dòng giu_cho_doan)
--                       -> Đo TRƯỚC khi có Index -> Tạo Index -> Đo SAU
-- Chạy SAU khi đã có 20 bảng + dữ liệu mẫu + 03_View.sql.
-- Chạy TỪNG PHẦN (bôi đen + F5), không chạy cả file một lần, để kịp chụp Execution Plan.
-- ============================================================================
USE quan_ly_ve_tau_hoa;
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;   -- bắt buộc cho Filtered Index
GO

-- ============================================================================
-- PHẦN 1: SINH DỮ LIỆU LỚN
--   80 chuyến (mac_tau 'PF01'..'PF08' x 10 ngày) trên tuyến BN_NAM (10 ga, 9 đoạn)
--   x 8 toa mới 'PERF-TOA-xx' x 40 ghế = 320 ghế/chuyến
--   Mỗi ghế bán 2 vé nối chặng (ga 1->6 và ga 6->10) => đủ 9 đoạn/ghế
--   => giu_cho_doan = 80 x 320 x 9 = 230.400 dòng ; ve = don_dat_ve = thanh_toan = 51.200
-- Dữ liệu sinh ra có tiền tố PF / PERF / PVE nên tách biệt hẳn dữ liệu mẫu gốc.
--
-- LƯU Ý TRIGGER: script TẠM TẮT trigger trên các bảng được nạp (các trigger của bạn
-- như tự sinh lịch chạy, khóa lịch trình ga, cập nhật tổng đơn... sẽ xung đột với
-- nạp hàng loạt), rồi BẬT LẠI ngay sau khi xong. Dữ liệu tự bảo đảm đúng ràng buộc.
-- ============================================================================
SET NOCOUNT ON;
SET XACT_ABORT ON;

IF EXISTS (SELECT 1 FROM dbo.chuyen_tau WHERE mac_tau LIKE 'PF%')
    THROW 50001, N'Đã có dữ liệu PERF. Chạy khối DỌN DẸP ở cuối file trước khi sinh lại.', 1;

BEGIN TRY
    DISABLE TRIGGER ALL ON dbo.chuyen_tau;
    DISABLE TRIGGER ALL ON dbo.chuyen_tau_toa_xe;
    DISABLE TRIGGER ALL ON dbo.lich_trinh_ga;
    DISABLE TRIGGER ALL ON dbo.don_dat_ve;
    DISABLE TRIGGER ALL ON dbo.ve;
    DISABLE TRIGGER ALL ON dbo.giu_cho_doan;
    DISABLE TRIGGER ALL ON dbo.thanh_toan;

    BEGIN TRANSACTION;

    DECLARE @now DATETIMEOFFSET(0) = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');
    DECLARE @ngay0 DATE = CAST(DATEADD(DAY, 10, @now) AS DATE);

    DECLARE @hang_nmdh BIGINT = (SELECT id FROM dbo.hang_cho WHERE ma_hang = 'NMDH');
    DECLARE @tuyen_nam BIGINT = (SELECT id FROM dbo.tuyen_duong_sat WHERE ma_tuyen = 'BN_NAM');
    DECLARE @dt_nl     BIGINT = (SELECT id FROM dbo.doi_tuong_khach WHERE ma_doi_tuong = 'NGUOI_LON');
    DECLARE @pbg_id    BIGINT = (SELECT id FROM dbo.phien_ban_gia WHERE tuyen_id = @tuyen_nam AND hang_cho_id = @hang_nmdh);
    DECLARE @don_gia   DECIMAL(12,0) = (SELECT don_gia_km FROM dbo.phien_ban_gia WHERE id = @pbg_id);

    -- 1.1 Toa & ghế mới (8 toa x 40 ghế ngồi mềm)
    INSERT INTO dbo.toa_xe (ma_toa, hang_cho_id, ten_toa)
    SELECT 'PERF-TOA-' + RIGHT('0' + CAST(s.value AS VARCHAR(2)), 2), @hang_nmdh,
           N'Toa PERF ' + CAST(s.value AS NVARCHAR(2))
    FROM GENERATE_SERIES(1, 8) AS s;

    INSERT INTO dbo.cho_ngoi (toa_xe_id, so_cho)
    SELECT t.id, RIGHT('0' + CAST(g.value AS VARCHAR(3)), 2)
    FROM dbo.toa_xe t
    CROSS JOIN GENERATE_SERIES(1, 40) AS g
    WHERE t.ma_toa LIKE 'PERF-TOA-%';

    -- 1.2 80 chuyến tàu (mỗi mac_tau chạy 1 chuyến/ngày, 10 ngày liên tiếp)
    INSERT INTO dbo.chuyen_tau (mac_tau, tuyen_id, ngay_khoi_hanh, gio_khoi_hanh, trang_thai)
    SELECT 'PF' + RIGHT('0' + CAST((s.value - 1) % 8 + 1 AS VARCHAR(2)), 2),
           @tuyen_nam,
           DATEADD(DAY, CAST((s.value - 1) / 8 AS INT), @ngay0),
           TODATETIMEOFFSET(DATEADD(MINUTE, 19 * 60 + 30,
               CAST(DATEADD(DAY, CAST((s.value - 1) / 8 AS INT), @ngay0) AS DATETIME2(0))), '+07:00'),
           'MO_BAN'
    FROM GENERATE_SERIES(1, 80) AS s;

    -- 1.3 Ghép 8 toa vào mỗi chuyến
    INSERT INTO dbo.chuyen_tau_toa_xe (chuyen_tau_id, toa_xe_id, so_thu_tu_toa)
    SELECT ct.id, tx.id, CAST(RIGHT(tx.ma_toa, 2) AS INT)
    FROM dbo.chuyen_tau ct
    CROSS JOIN dbo.toa_xe tx
    WHERE ct.mac_tau LIKE 'PF%' AND tx.ma_toa LIKE 'PERF-TOA-%';

    -- 1.4 Lịch trình ga (sao chép logic dữ liệu mẫu gốc: ga giữa dừng 5 phút)
    WITH lt AS (
        SELECT ct.id AS ct_id, l.thu_tu_dung, l.ga_id, l.km_tich_luy, l.phut_tu_ga_dau, ct.gio_khoi_hanh,
               MAX(l.thu_tu_dung) OVER (PARTITION BY ct.id) AS max_tt
        FROM dbo.chuyen_tau ct
        JOIN dbo.lo_trinh_tuyen l ON l.tuyen_id = ct.tuyen_id
        WHERE ct.mac_tau LIKE 'PF%'
    )
    INSERT INTO dbo.lich_trinh_ga (chuyen_tau_id, thu_tu_dung, ga_id, km_tich_luy, gio_den, gio_di)
    SELECT ct_id, thu_tu_dung, ga_id, km_tich_luy,
           CASE WHEN thu_tu_dung = 1      THEN NULL ELSE DATEADD(MINUTE, phut_tu_ga_dau, gio_khoi_hanh) END,
           CASE WHEN thu_tu_dung = max_tt THEN NULL
                WHEN thu_tu_dung = 1      THEN gio_khoi_hanh
                ELSE DATEADD(MINUTE, phut_tu_ga_dau + 5, gio_khoi_hanh) END
    FROM lt;

    -- 1.5 Bảng tạm "vé cần sinh": 1 dòng = 1 vé (chuyến x ghế x nửa hành trình)
    SELECT CAST(ROW_NUMBER() OVER (ORDER BY ct.id, cn.id, h.nua) AS INT) AS stt,
           ct.id            AS chuyen_tau_id,
           cn.id            AS cho_ngoi_id,
           h.thu_tu_di, h.thu_tu_den,
           a.ga_id          AS ga_di_id,
           b.ga_id          AS ga_den_id,
           CAST((b.km_tich_luy - a.km_tich_luy) * @don_gia AS DECIMAL(18,0)) AS gia_goc,
           CAST(ROUND((b.km_tich_luy - a.km_tich_luy) * @don_gia / 1000.0, 0) * 1000 AS DECIMAL(18,0)) AS gia_ve
    INTO #stage
    FROM dbo.chuyen_tau ct
    JOIN dbo.chuyen_tau_toa_xe ctx ON ctx.chuyen_tau_id = ct.id
    JOIN dbo.toa_xe tx             ON tx.id = ctx.toa_xe_id AND tx.ma_toa LIKE 'PERF-TOA-%'
    JOIN dbo.cho_ngoi cn           ON cn.toa_xe_id = tx.id
    CROSS JOIN (VALUES (1, 1, 6), (2, 6, 10)) AS h(nua, thu_tu_di, thu_tu_den)
    JOIN dbo.lich_trinh_ga a ON a.chuyen_tau_id = ct.id AND a.thu_tu_dung = h.thu_tu_di
    JOIN dbo.lich_trinh_ga b ON b.chuyen_tau_id = ct.id AND b.thu_tu_dung = h.thu_tu_den
    WHERE ct.mac_tau LIKE 'PF%';

    CREATE UNIQUE CLUSTERED INDEX cx_stage ON #stage(stt);

    -- 1.6 Đơn đặt vé (mỗi vé 1 đơn đã thanh toán; tao_luc rải đều 30 ngày gần nhất)
    INSERT INTO dbo.don_dat_ve (ma_don, ho_ten_nguoi_dat, sdt_lien_he, kenh_ban, tong_tien, het_han_luc, trang_thai, tao_luc)
    SELECT 'PERF-D-' + CAST(s.stt AS VARCHAR(10)),
           N'Khách PERF ' + CAST(s.stt AS NVARCHAR(10)),
           '0900000000',
           CASE WHEN s.stt % 3 = 0 THEN 'TAI_QUAY' ELSE 'ONLINE' END,
           s.gia_ve,
           DATEADD(MINUTE, -CAST(s.stt % 43200 AS INT), @now),
           'DA_THANH_TOAN',
           DATEADD(MINUTE, -CAST(s.stt % 43200 AS INT), @now)
    FROM #stage s;

    -- 1.7 Vé (Snapshot giá theo BR08: gia_goc thô, làm tròn 1 lần ra gia_ve)
    INSERT INTO dbo.ve (ma_ve, don_dat_ve_id, chuyen_tau_id, cho_ngoi_id, ga_di_id, ga_den_id,
                        thu_tu_ga_di, thu_tu_ga_den, phien_ban_gia_id, doi_tuong_id,
                        ho_ten_hk, loai_giay_to, gia_goc, so_tien_giam, gia_ve, trang_thai)
    SELECT 'PVE-' + CAST(s.stt AS VARCHAR(10)), d.id, s.chuyen_tau_id, s.cho_ngoi_id,
           s.ga_di_id, s.ga_den_id, s.thu_tu_di, s.thu_tu_den, @pbg_id, @dt_nl,
           N'Khách PERF ' + CAST(s.stt AS NVARCHAR(10)), 'CCCD', s.gia_goc, 0, s.gia_ve, 'DA_XUAT'
    FROM #stage s
    JOIN dbo.don_dat_ve d ON d.ma_don = 'PERF-D-' + CAST(s.stt AS VARCHAR(10));

    -- 1.8 Khóa đoạn ghế: mỗi vé khóa các đoạn [thu_tu_ga_di .. thu_tu_ga_den - 1]
    INSERT INTO dbo.giu_cho_doan (chuyen_tau_id, cho_ngoi_id, thu_tu_doan, ve_id, het_han_luc)
    SELECT v.chuyen_tau_id, v.cho_ngoi_id, gs.value, v.id, NULL
    FROM dbo.ve v
    CROSS APPLY GENERATE_SERIES(v.thu_tu_ga_di, v.thu_tu_ga_den - 1) AS gs
    WHERE v.ma_ve LIKE 'PVE-%';

    -- 1.9 Thanh toán (luân phiên 4 phương thức)
    INSERT INTO dbo.thanh_toan (don_dat_ve_id, phuong_thuc, so_tien, request_key, trang_thai, thanh_toan_luc)
    SELECT d.id,
           CHOOSE(s.stt % 4 + 1, 'TIEN_MAT', 'VIETQR', 'CHUYEN_KHOAN', 'THE_NGAN_HANG'),
           s.gia_ve,
           'PERF-REQ-' + CAST(s.stt AS VARCHAR(10)),
           'THANH_CONG',
           DATEADD(MINUTE, -CAST(s.stt % 43200 AS INT), @now)
    FROM #stage s
    JOIN dbo.don_dat_ve d ON d.ma_don = 'PERF-D-' + CAST(s.stt AS VARCHAR(10));

    DROP TABLE #stage;
    COMMIT TRANSACTION;

    ENABLE TRIGGER ALL ON dbo.chuyen_tau;
    ENABLE TRIGGER ALL ON dbo.chuyen_tau_toa_xe;
    ENABLE TRIGGER ALL ON dbo.lich_trinh_ga;
    ENABLE TRIGGER ALL ON dbo.don_dat_ve;
    ENABLE TRIGGER ALL ON dbo.ve;
    ENABLE TRIGGER ALL ON dbo.giu_cho_doan;
    ENABLE TRIGGER ALL ON dbo.thanh_toan;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    -- Luôn bật lại trigger kể cả khi lỗi
    ENABLE TRIGGER ALL ON dbo.chuyen_tau;
    ENABLE TRIGGER ALL ON dbo.chuyen_tau_toa_xe;
    ENABLE TRIGGER ALL ON dbo.lich_trinh_ga;
    ENABLE TRIGGER ALL ON dbo.don_dat_ve;
    ENABLE TRIGGER ALL ON dbo.ve;
    ENABLE TRIGGER ALL ON dbo.giu_cho_doan;
    ENABLE TRIGGER ALL ON dbo.thanh_toan;
    THROW;
END CATCH;
GO

-- Kiểm tra số dòng sau khi sinh (giu_cho_doan phải >= 200.000)
SELECT N'giu_cho_doan' AS bang, COUNT(*) AS so_dong FROM dbo.giu_cho_doan
UNION ALL SELECT N've',           COUNT(*) FROM dbo.ve
UNION ALL SELECT N'don_dat_ve',   COUNT(*) FROM dbo.don_dat_ve
UNION ALL SELECT N'thanh_toan',   COUNT(*) FROM dbo.thanh_toan;
GO

-- ============================================================================
-- PHẦN 2: KHỐI ĐO HIỆU NĂNG (thủ tục tạm, dùng lại cho cả TRƯỚC và SAU)
-- 6 truy vấn đại diện cho thao tác thực tế của hệ thống.
-- ============================================================================
IF OBJECT_ID('tempdb..#sp_do_hieu_nang') IS NOT NULL DROP PROCEDURE #sp_do_hieu_nang;
GO
CREATE PROCEDURE #sp_do_hieu_nang @nhan NVARCHAR(20)
WITH RECOMPILE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ct  BIGINT = (SELECT TOP 1 id FROM dbo.chuyen_tau WHERE mac_tau = 'PF01' ORDER BY ngay_khoi_hanh);
    DECLARE @ve  BIGINT = (SELECT id FROM dbo.ve WHERE ma_ve = 'PVE-25600');
    DECLARE @don BIGINT = (SELECT don_dat_ve_id FROM dbo.ve WHERE id = @ve);
    DECLARE @now DATETIMEOFFSET(0) = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');
    DECLARE @tu  DATETIMEOFFSET(0) = DATEADD(DAY, -7, @now);
    DECLARE @n BIGINT, @s DECIMAL(18,0);

    PRINT N'>>>>>> ' + @nhan + N' | T1: tìm khóa đoạn theo ve_id (hoàn/hủy vé giải phóng ghế)';
    SELECT @n = COUNT(*) FROM dbo.giu_cho_doan WHERE ve_id = @ve;

    PRINT N'>>>>>> ' + @nhan + N' | T2: quét khóa đoạn đã hết hạn (dọn giữ chỗ)';
    SELECT @n = COUNT(*) FROM dbo.giu_cho_doan WHERE het_han_luc IS NOT NULL AND het_han_luc < @now;

    PRINT N'>>>>>> ' + @nhan + N' | T3: các vé của một đơn';
    SELECT @n = COUNT(*), @s = SUM(gia_ve) FROM dbo.ve WHERE don_dat_ve_id = @don;

    PRINT N'>>>>>> ' + @nhan + N' | T4: doanh thu một chuyến (vw_doanh_thu_theo_chuyen)';
    SELECT @n = tong_ve, @s = doanh_thu_ve FROM dbo.vw_doanh_thu_theo_chuyen WHERE chuyen_tau_id = @ct;

    PRINT N'>>>>>> ' + @nhan + N' | T5: doanh thu 7 ngày gần nhất theo khoảng thời gian';
    SELECT @s = SUM(so_tien) FROM dbo.thanh_toan WHERE trang_thai = 'THANH_CONG' AND thanh_toan_luc >= @tu AND thanh_toan_luc <= @now;

    PRINT N'>>>>>> ' + @nhan + N' | T6: lấp đầy các đoạn của một chuyến (vw_lap_day_theo_doan)';
    SELECT @n = SUM(cho_da_khoa) FROM dbo.vw_lap_day_theo_doan WHERE chuyen_tau_id = @ct;
END;
GO

-- ============================================================================
-- PHẦN 3: ĐO "TRƯỚC" (chưa có Index tối ưu)
-- Trước khi bấm F5: bật Include Actual Execution Plan (Ctrl+M).
-- Xem tab Messages để chép "logical reads" của từng truy vấn; chụp plan từng T.
-- ============================================================================
DROP INDEX IF EXISTS ix_gcd_ve               ON dbo.giu_cho_doan;
DROP INDEX IF EXISTS ix_gcd_het_han          ON dbo.giu_cho_doan;
DROP INDEX IF EXISTS ix_ve_don               ON dbo.ve;
DROP INDEX IF EXISTS ix_ve_chuyen_trang_thai ON dbo.ve;
DROP INDEX IF EXISTS ix_thanh_toan_luc       ON dbo.thanh_toan;
DROP INDEX IF EXISTS ix_don_giu_cho_het_han  ON dbo.don_dat_ve;
GO
UPDATE STATISTICS dbo.giu_cho_doan; UPDATE STATISTICS dbo.ve;
UPDATE STATISTICS dbo.thanh_toan;   UPDATE STATISTICS dbo.don_dat_ve;
GO
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
EXEC #sp_do_hieu_nang N'TRUOC';
SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO

-- ============================================================================
-- PHẦN 4: TẠO INDEX TỐI ƯU
-- Nguyên tắc: chỉ đánh Index cho truy vấn thật sự quét bảng. PK(chuyen_tau_id,
-- cho_ngoi_id, thu_tu_doan) của giu_cho_doan đã phục vụ tốt việc tra theo chuyến/đoạn
-- (T6) nên KHÔNG tạo thêm Index cho nhánh đó => tránh Index thừa làm chậm INSERT/DELETE.
-- ============================================================================
-- T1: FK ve_id của giu_cho_doan chưa có Index -> quét toàn bảng 230k dòng
CREATE NONCLUSTERED INDEX ix_gcd_ve
    ON dbo.giu_cho_doan (ve_id);

-- T2: chỉ các dòng còn hạn TTL (đang giữ chỗ) mới có het_han_luc -> Filtered Index rất nhỏ
CREATE NONCLUSTERED INDEX ix_gcd_het_han
    ON dbo.giu_cho_doan (het_han_luc)
    WHERE het_han_luc IS NOT NULL;

-- T3: tra vé theo đơn; INCLUDE để không cần Key Lookup
CREATE NONCLUSTERED INDEX ix_ve_don
    ON dbo.ve (don_dat_ve_id) INCLUDE (trang_thai, gia_ve);

-- T4: gom vé/doanh thu theo chuyến
CREATE NONCLUSTERED INDEX ix_ve_chuyen_trang_thai
    ON dbo.ve (chuyen_tau_id, trang_thai) INCLUDE (gia_ve);

-- T5: doanh thu theo khoảng thời gian (Covering Index)
CREATE NONCLUSTERED INDEX ix_thanh_toan_luc
    ON dbo.thanh_toan (thanh_toan_luc) INCLUDE (trang_thai, so_tien, don_dat_ve_id);

-- Quét đơn GIU_CHO quá hạn (phục vụ sp_giai_phong_het_han)
CREATE NONCLUSTERED INDEX ix_don_giu_cho_het_han
    ON dbo.don_dat_ve (het_han_luc)
    WHERE trang_thai = 'GIU_CHO';
GO
UPDATE STATISTICS dbo.giu_cho_doan; UPDATE STATISTICS dbo.ve;
UPDATE STATISTICS dbo.thanh_toan;   UPDATE STATISTICS dbo.don_dat_ve;
GO

-- ============================================================================
-- PHẦN 5: ĐO "SAU" (đã có Index) - chạy lại đúng khối đo cũ để so sánh
-- ============================================================================
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
EXEC #sp_do_hieu_nang N'SAU';
SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO

-- Dung lượng các Index vừa tạo (đưa vào báo cáo để nêu chi phí lưu trữ)
SELECT OBJECT_NAME(i.object_id) AS bang, i.name AS ten_index,
       CAST(SUM(ps.used_page_count) * 8 / 1024.0 AS DECIMAL(10,2)) AS dung_luong_mb
FROM sys.indexes i
JOIN sys.dm_db_partition_stats ps ON ps.object_id = i.object_id AND ps.index_id = i.index_id
WHERE i.name LIKE 'ix[_]%'
GROUP BY i.object_id, i.name
ORDER BY bang, ten_index;
GO

