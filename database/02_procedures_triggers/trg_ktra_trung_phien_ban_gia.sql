USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Trigger 4: Kiểm tra trùng khoảng thời gian phiên bản giá đang HOAT_DONG (BR07)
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
            ON  p.tuyen_id    = i.tuyen_id
            AND p.hang_cho_id = i.hang_cho_id
            AND p.id         <> i.id
            AND p.trang_thai  = 'HOAT_DONG'
        WHERE i.trang_thai = 'HOAT_DONG'
          AND i.tu_ngay    < p.den_ngay
          AND p.tu_ngay    < i.den_ngay
    )
    BEGIN
        THROW 51004,
              N'Lỗi BR07: Phiên bản giá đang hoạt động bị trùng khoảng thời gian áp dụng trên cùng tuyến và hạng chỗ.',
              1;
    END;
END;
GO
