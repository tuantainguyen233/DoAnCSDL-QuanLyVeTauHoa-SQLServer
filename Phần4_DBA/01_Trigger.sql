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
--Trigger 3 – Cập nhật tổng tiền đơn
 


CREATE OR ALTER TRIGGER dbo.trg_CapNhatTongTienDon
ON dbo.ve
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    -- Lấy danh sách đơn hàng bị ảnh hưởng
    ;WITH DonBiAnhHuong AS
    (
        SELECT don_dat_ve_id
        FROM inserted

        UNION

        SELECT don_dat_ve_id
        FROM deleted
    )
    UPDATE d
    SET d.tong_tien =
    (
        SELECT COALESCE(SUM(v.gia_ve), 0)
        FROM dbo.ve AS v
        WHERE v.don_dat_ve_id = d.id
    )
    FROM dbo.don_dat_ve AS d
    INNER JOIN DonBiAnhHuong AS a
        ON a.don_dat_ve_id = d.id;

END;
GO
--Kiểm thử
SELECT
    d.ma_don,
    d.tong_tien,
    v.ma_ve,
    v.gia_ve
FROM dbo.don_dat_ve d
JOIN dbo.ve v
    ON d.id = v.don_dat_ve_id
WHERE d.ma_don = 'DDV-SE1-001';

--Thử sửa giá vé

BEGIN TRANSACTION;

-- Tăng giá vé thử nghiệm 1.000 đồng
UPDATE dbo.ve
SET gia_ve = gia_ve + 1000
WHERE ma_ve = 'VE-SE1-001';

-- Kiểm tra tổng tiền đơn
SELECT
    d.ma_don,
    d.tong_tien,
    v.ma_ve,
    v.gia_ve
FROM dbo.don_dat_ve d
JOIN dbo.ve v
    ON d.id = v.don_dat_ve_id
WHERE d.ma_don = 'DDV-SE1-001';

-- Hoàn tác dữ liệu thử nghiệm
ROLLBACK TRANSACTION;
GO
SELECT
    ma_don,
    tong_tien
FROM dbo.don_dat_ve
WHERE ma_don = 'DDV-SE1-001';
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


--Trigger 5, 6, 7 – Audit Log

-- =====================================================
-- TRIGGER 5: AUDIT DON_DAT_VE
-- =====================================================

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
            SESSION_CONTEXT(N'nguoi_dung_id')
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

-- =====================================================
-- TRIGGER 6: AUDIT VE
-- =====================================================

CREATE OR ALTER TRIGGER dbo.trg_Audit_Ve
ON dbo.ve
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

        've',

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

-- =====================================================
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







