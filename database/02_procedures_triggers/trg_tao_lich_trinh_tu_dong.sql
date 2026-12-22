USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Trigger 1: Tự sinh lịch trình ga khi tạo chuyến tàu (có NOT EXISTS chống trùng pk_lich_trinh_ga)
CREATE OR ALTER TRIGGER dbo.trg_TaoLichTrinhTuDong
ON dbo.chuyen_tau
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    ;WITH LichTrinh AS
    (
        SELECT
            i.id AS chuyen_tau_id,
            i.gio_khoi_hanh,
            l.thu_tu_dung,
            l.ga_id,
            l.km_tich_luy,
            l.phut_tu_ga_dau,
            MAX(l.thu_tu_dung) OVER (PARTITION BY i.id) AS ga_cuoi
        FROM inserted AS i
        INNER JOIN dbo.lo_trinh_tuyen AS l
            ON l.tuyen_id = i.tuyen_id
    )
    INSERT INTO dbo.lich_trinh_ga
    (
        chuyen_tau_id,
        thu_tu_dung,
        ga_id,
        km_tich_luy,
        gio_den,
        gio_di
    )
    SELECT
        lt.chuyen_tau_id,
        lt.thu_tu_dung,
        lt.ga_id,
        lt.km_tich_luy,
        CASE
            WHEN lt.thu_tu_dung = 1 THEN NULL
            ELSE DATEADD(MINUTE, lt.phut_tu_ga_dau, lt.gio_khoi_hanh)
        END,
        CASE
            WHEN lt.thu_tu_dung = lt.ga_cuoi THEN NULL
            WHEN lt.thu_tu_dung = 1          THEN lt.gio_khoi_hanh
            ELSE DATEADD(MINUTE, lt.phut_tu_ga_dau + 5, lt.gio_khoi_hanh)
        END
    FROM LichTrinh AS lt
    WHERE NOT EXISTS
    (
        SELECT 1
        FROM dbo.lich_trinh_ga AS existing
        WHERE existing.chuyen_tau_id = lt.chuyen_tau_id
          AND existing.thu_tu_dung   = lt.thu_tu_dung
    );
END;
GO
