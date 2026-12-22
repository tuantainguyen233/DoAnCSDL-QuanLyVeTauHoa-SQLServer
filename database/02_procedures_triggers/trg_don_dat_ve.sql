USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Trigger 5: Audit bảng don_dat_ve (đọc SESSION_CONTEXT key nguoi_thuc_hien_id)
CREATE OR ALTER TRIGGER dbo.trg_Audit_DonDatVe
ON dbo.don_dat_ve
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
            SESSION_CONTEXT(N'nguoi_thuc_hien_id')
        ),

        'don_dat_ve',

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
