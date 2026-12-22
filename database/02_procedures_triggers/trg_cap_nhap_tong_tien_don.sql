USE quan_ly_ve_tau_hoa;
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