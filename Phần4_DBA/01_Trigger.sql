
CREATE OR ALTER TRIGGER dbo.trg_TV4_TaoLichTrinhTuDong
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

            MAX(l.thu_tu_dung) OVER (
                PARTITION BY i.id
            ) AS ga_cuoi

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
        chuyen_tau_id,
        thu_tu_dung,
        ga_id,
        km_tich_luy,

        CASE
            WHEN thu_tu_dung = 1 THEN NULL
            ELSE DATEADD(
                MINUTE,
                phut_tu_ga_dau,
                gio_khoi_hanh
            )
        END,

        CASE
            WHEN thu_tu_dung = ga_cuoi THEN NULL
            WHEN thu_tu_dung = 1 THEN gio_khoi_hanh
            ELSE DATEADD(
                MINUTE,
                phut_tu_ga_dau + 5,
                gio_khoi_hanh
            )
        END

    FROM LichTrinh;
END;
GO
