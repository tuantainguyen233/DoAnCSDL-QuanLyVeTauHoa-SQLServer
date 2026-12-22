USE quan_ly_ve_tau_hoa;
GO


-- TRIGGER 7: AUDIT THANH_TOAN
-- =====================================================

CREATE OR ALTER TRIGGER dbo.trg_Audit_ThanhToan
ON dbo.thanh_toan
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    ;WITH ThayDoi AS
    (
        SELECT id FROM inserted
        UNION
        SELECT id FROM deleted
    )
    INSERT INTO dbo.lich_su_audit
    (
        nguoi_thuc_hien_id,
        ten_bang,
        ma_ban_ghi,
        hanh_dong,
        du_lieu_cu,
        du_lieu_moi
    )
    SELECT
        TRY_CONVERT(
            BIGINT,
            SESSION_CONTEXT(N'nguoi_dung_id')
        ),

        'thanh_toan',

        CONVERT(NVARCHAR(100), t.id),

        CASE
            WHEN d.id IS NULL THEN 'INSERT'
            WHEN i.id IS NULL THEN 'DELETE'
            ELSE 'UPDATE'
        END,

        (
            SELECT d.*
            FROM deleted AS d
            WHERE d.id = t.id
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
        ),

        (
            SELECT i.*
            FROM inserted AS i
            WHERE i.id = t.id
            FOR JSON PATH, WITHOUT_ARRAY_WRAPPER
        )

    FROM ThayDoi AS t
    LEFT JOIN inserted AS i ON i.id = t.id
    LEFT JOIN deleted AS d ON d.id = t.id;
END;
GO

SELECT
    name,
    OBJECT_NAME(parent_id) AS BangTacDong
FROM sys.triggers
WHERE name IN
(
    'trg_Audit_DonDatVe',
    'trg_Audit_Ve',
    'trg_Audit_ThanhToan'
);


BEGIN TRANSACTION;

-- Thử kích hoạt Trigger Audit
UPDATE dbo.thanh_toan
SET trang_thai = trang_thai
WHERE id =
(
    SELECT MIN(id)
    FROM dbo.thanh_toan
);

-- Xem nhật ký vừa được ghi
SELECT TOP 5
    id,
    ten_bang,
    ma_ban_ghi,
    hanh_dong,
    du_lieu_cu,
    du_lieu_moi,
    thoi_gian
FROM dbo.lich_su_audit
ORDER BY id DESC;

ROLLBACK TRANSACTION;
GO
