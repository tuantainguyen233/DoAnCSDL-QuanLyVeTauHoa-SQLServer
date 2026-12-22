-- File kiểm thử riêng cho 07 Trigger (đã tách ra khỏi các file tạo Trigger trong 02_procedures_triggers/)
-- Chỉ chạy file này khi cần kiểm chứng hoạt động của Trigger; mọi thao tác ghi đều nằm trong ROLLBACK TRANSACTION.

USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET NOCOUNT ON;
GO

-- =====================================================
-- 1. Kiểm thử trg_TaoLichTrinhTuDong
-- =====================================================
BEGIN TRANSACTION;

DECLARE @TuyenID BIGINT;
SELECT @TuyenID = id FROM dbo.tuyen_duong_sat WHERE ma_tuyen = 'HN_VI';

INSERT INTO dbo.chuyen_tau (mac_tau, tuyen_id, ngay_khoi_hanh, gio_khoi_hanh, trang_thai)
VALUES ('TEST_TRG', @TuyenID, '2027-01-15', '2027-01-15 08:00:00 +07:00', 'CHUA_MO_BAN');

SELECT ct.mac_tau, lt.thu_tu_dung, g.ten_ga, lt.km_tich_luy, lt.gio_den, lt.gio_di
FROM dbo.lich_trinh_ga AS lt
JOIN dbo.chuyen_tau    AS ct ON ct.id = lt.chuyen_tau_id
JOIN dbo.ga_tau        AS g  ON g.id  = lt.ga_id
WHERE ct.mac_tau = 'TEST_TRG'
ORDER BY lt.thu_tu_dung;

ROLLBACK TRANSACTION;
GO

-- =====================================================
-- 2. Kiểm thử trg_KhoaLichTrinhSauMoBan
-- =====================================================
BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.lich_trinh_ga
    SET km_tich_luy = km_tich_luy + 1
    WHERE chuyen_tau_id = (SELECT TOP (1) id FROM dbo.chuyen_tau WHERE mac_tau = 'SE1' ORDER BY id DESC)
      AND thu_tu_dung = 2;

    PRINT N'LỖI: Trigger trg_KhoaLichTrinhSauMoBan chưa chặn sửa lịch trình sau khi MO_BAN.';
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    PRINT N'PASS trg_KhoaLichTrinhSauMoBan: ' + ERROR_MESSAGE();
END CATCH;
GO

-- =====================================================
-- 3. Kiểm thử trg_CapNhatTongTienDon
-- =====================================================
BEGIN TRANSACTION;

UPDATE dbo.ve
SET gia_goc = gia_goc + 1000,
    gia_ve  = gia_ve + 1000
WHERE ma_ve = 'VE-SE1-001';

SELECT d.ma_don, d.tong_tien, v.ma_ve, v.gia_ve
FROM dbo.don_dat_ve AS d
JOIN dbo.ve         AS v ON d.id = v.don_dat_ve_id
WHERE d.ma_don = 'DDV-SE1-001';

ROLLBACK TRANSACTION;
GO

-- =====================================================
-- 4. Kiểm thử trg_KiemTraTrungPhienBanGia
-- =====================================================
BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.phien_ban_gia (tuyen_id, hang_cho_id, don_gia_km, tu_ngay, den_ngay, trang_thai)
    SELECT TOP (1) tuyen_id, hang_cho_id, don_gia_km, DATEADD(DAY, 1, tu_ngay), den_ngay, 'HOAT_DONG'
    FROM dbo.phien_ban_gia
    WHERE trang_thai = 'HOAT_DONG'
    ORDER BY id;

    PRINT N'LỖI: Trigger trg_KiemTraTrungPhienBanGia chưa chặn phiên bản giá bị trùng.';
    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    PRINT N'PASS trg_KiemTraTrungPhienBanGia: ' + ERROR_MESSAGE();
END CATCH;
GO

-- =====================================================
-- 5. Kiểm thử trg_Audit_ThanhToan + SESSION_CONTEXT(N'nguoi_thuc_hien_id')
-- =====================================================
BEGIN TRANSACTION;

DECLARE @admin_id BIGINT = (SELECT TOP (1) id FROM dbo.nguoi_dung WHERE ten_dang_nhap = 'admin_01');
EXEC sys.sp_set_session_context @key = N'nguoi_thuc_hien_id', @value = @admin_id, @read_only = 0;

UPDATE dbo.thanh_toan
SET trang_thai = trang_thai
WHERE id = (SELECT MIN(id) FROM dbo.thanh_toan);

SELECT TOP (5) id, nguoi_thuc_hien_id, ten_bang, ma_ban_ghi, hanh_dong, thoi_gian
FROM dbo.lich_su_audit
ORDER BY id DESC;

ROLLBACK TRANSACTION;
GO
