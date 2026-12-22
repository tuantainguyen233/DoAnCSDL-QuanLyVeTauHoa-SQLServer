USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Trigger 2: Khóa lịch trình ga sau khi chuyến tàu đã mở bán / chuyển trạng thái (BR06)
CREATE OR ALTER TRIGGER dbo.trg_KhoaLichTrinhSauMoBan
ON dbo.lich_trinh_ga
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS
    (
        SELECT 1
        FROM
        (
            SELECT chuyen_tau_id FROM inserted
            UNION
            SELECT chuyen_tau_id FROM deleted
        ) AS ds
        INNER JOIN dbo.chuyen_tau AS ct
            ON ct.id = ds.chuyen_tau_id
        WHERE ct.trang_thai <> 'CHUA_MO_BAN'
    )
    BEGIN
        THROW 51002,
              N'Không thể thay đổi lịch trình vì chuyến tàu đã mở bán hoặc đã chuyển trạng thái.',
              1;
    END;
END;
GO
