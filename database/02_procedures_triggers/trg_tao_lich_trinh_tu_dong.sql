USE quan_ly_ve_tau_hoa;
GO
--Trigger 1 – Tự sinh lịch trình ga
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




BEGIN TRANSACTION;

DECLARE @TuyenID BIGINT;

SELECT @TuyenID = id
FROM dbo.tuyen_duong_sat
WHERE ma_tuyen = 'HN_VI';

-- Thêm một chuyến tàu thử
INSERT INTO dbo.chuyen_tau
(
    mac_tau,
    tuyen_id,
    ngay_khoi_hanh,
    gio_khoi_hanh,
    trang_thai
)
VALUES
(
    'TEST',
    @TuyenID,
    '2027-01-15',
    '2027-01-15 08:00:00 +07:00',
    'CHUA_MO_BAN'
);

-- Kiểm tra lịch trình được tự sinh
SELECT
    ct.mac_tau,
    lt.thu_tu_dung,
    g.ten_ga,
    lt.km_tich_luy,
    lt.gio_den,
    lt.gio_di
FROM dbo.lich_trinh_ga lt
JOIN dbo.chuyen_tau ct
    ON ct.id = lt.chuyen_tau_id
JOIN dbo.ga_tau g
    ON g.id = lt.ga_id
WHERE ct.mac_tau = 'TEST'
ORDER BY lt.thu_tu_dung;

-- Hoàn tác dữ liệu thử
ROLLBACK TRANSACTION;
GO

