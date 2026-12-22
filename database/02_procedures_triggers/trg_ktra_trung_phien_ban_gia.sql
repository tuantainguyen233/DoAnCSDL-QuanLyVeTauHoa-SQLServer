USE quan_ly_ve_tau_hoa;
GO



--Trigger 4 – Chống trùng phiên bản giá


-- =====================================================
-- TRIGGER 4: KIEM TRA TRUNG PHIEN BAN GIA (BR07)
-- =====================================================

CREATE OR ALTER TRIGGER dbo.trg_KiemTraTrungPhienBanGia
ON dbo.phien_ban_gia
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS
    (
        SELECT 1
        FROM inserted AS i
        INNER JOIN dbo.phien_ban_gia AS p
            ON p.tuyen_id = i.tuyen_id
            AND p.hang_cho_id = i.hang_cho_id
            AND p.id <> i.id

        -- Kiểm tra hai khoảng thời gian có chồng lấn không
        WHERE i.tu_ngay < p.den_ngay
          AND p.tu_ngay < i.den_ngay
    )
    BEGIN
        THROW 51004,
              N'Lỗi BR07: Phiên bản giá bị trùng khoảng thời gian áp dụng trên cùng tuyến và hạng chỗ.',
              1;
    END;
END;
GO
--Kiểm thử

BEGIN TRY
    BEGIN TRANSACTION;

    -- Lấy một phiên bản giá mẫu
    INSERT INTO dbo.phien_ban_gia
    (
        tuyen_id,
        hang_cho_id,
        don_gia_km,
        tu_ngay,
        den_ngay,
        trang_thai
    )
    SELECT TOP 1
        tuyen_id,
        hang_cho_id,
        don_gia_km,
        DATEADD(DAY, 1, tu_ngay),
        den_ngay,
        'HOAT_DONG'
    FROM dbo.phien_ban_gia
    ORDER BY id;

    -- Nếu không bị Trigger chặn thì có vấn đề
    PRINT N'LỖI: Trigger chưa chặn phiên bản giá bị trùng.';

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH

    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;

    PRINT N'ĐÃ CHẶN ĐÚNG PHIÊN BẢN GIÁ BỊ TRÙNG!';
    PRINT ERROR_MESSAGE();

END CATCH;
GO
--Kiểm tra dữ liệu mẫu ko bị thay đổi
SELECT
    td.ma_tuyen,
    hc.ma_hang,
    p.don_gia_km,
    p.tu_ngay,
    p.den_ngay
FROM dbo.phien_ban_gia p
JOIN dbo.tuyen_duong_sat td
    ON td.id = p.tuyen_id
JOIN dbo.hang_cho hc
    ON hc.id = p.hang_cho_id
ORDER BY td.ma_tuyen, hc.ma_hang;
GO

