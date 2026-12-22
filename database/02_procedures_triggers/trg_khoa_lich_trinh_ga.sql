USE quan_ly_ve_tau_hoa;
GO

--Trigger 2 – Khóa lịch trình ga


CREATE OR ALTER TRIGGER dbo.trg_KhoaLichTrinhSauMoBan
ON dbo.lich_trinh_ga
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Kiểm tra các chuyến tàu có lịch trình vừa bị thay đổi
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

--Ktra
SELECT
    name,
    OBJECT_NAME(parent_id) AS BangTacDong
FROM sys.triggers
WHERE name = 'trg_KhoaLichTrinhSauMoBan';


--Kiểm thử
UPDATE dbo.lich_trinh_ga
SET km_tich_luy = km_tich_luy + 1
WHERE chuyen_tau_id =
(
    SELECT id
    FROM dbo.chuyen_tau
    WHERE mac_tau = 'SE1'
      AND ngay_khoi_hanh = '2026-12-23'
)
AND thu_tu_dung = 2;


SELECT
    ct.mac_tau,
    ct.trang_thai,
    lt.thu_tu_dung,
    lt.km_tich_luy
FROM dbo.lich_trinh_ga lt
JOIN dbo.chuyen_tau ct
    ON ct.id = lt.chuyen_tau_id
WHERE ct.mac_tau = 'SE1'
  AND ct.ngay_khoi_hanh = '2026-12-23'
  AND lt.thu_tu_dung = 2;
GO