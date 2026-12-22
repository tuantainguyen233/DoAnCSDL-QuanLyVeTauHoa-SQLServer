USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

-- Trigger 3: Cập nhật tổng tiền đơn (chỉ tính vé hiệu lực, loại trừ DA_DOI, DA_HUY, HET_HAN)
CREATE OR ALTER TRIGGER dbo.trg_CapNhatTongTienDon
ON dbo.ve
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;

    ;WITH DonBiAnhHuong AS
    (
        SELECT don_dat_ve_id FROM inserted
        UNION
        SELECT don_dat_ve_id FROM deleted
    )
    UPDATE d
    SET d.tong_tien =
    (
        SELECT COALESCE(SUM(v.gia_ve), 0)
        FROM dbo.ve AS v
        WHERE v.don_dat_ve_id = d.id
          AND v.trang_thai NOT IN ('DA_DOI', 'DA_HUY', 'HET_HAN')
    )
    FROM dbo.don_dat_ve AS d
    INNER JOIN DonBiAnhHuong AS a
        ON a.don_dat_ve_id = d.id;
END;
GO
