
USE quan_ly_ve_tau_hoa;
GO
--sp mở ca
CREATE OR ALTER PROCEDURE dbo.sp_mo_ca
    @nhan_vien_id BIGINT,
    @ga_id BIGINT,
    @tien_dau_ca DECIMAL(18,0)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 1. Kiểm tra mã nhân viên
        IF NOT EXISTS (
            SELECT 1
            FROM dbo.nguoi_dung
            WHERE id = @nhan_vien_id
        )
        BEGIN
            THROW 50001, N'Nhân viên không tồn tại!', 1;
        END;

        -- 2. Kiểm tra mã ga
        IF NOT EXISTS (
            SELECT 1
            FROM dbo.ga_tau
            WHERE id = @ga_id
        )
        BEGIN
            THROW 50002, N'Ga tàu không tồn tại!', 1;
        END;

        -- 3. Kiểm tra tiền đầu ca
        IF @tien_dau_ca IS NULL OR @tien_dau_ca < 0
        BEGIN
            THROW 50003, N'Tiền đầu ca không hợp lệ!', 1;
        END;

        -- 4. Kiểm tra nhân viên đã có ca chưa đóng
        IF EXISTS (
            SELECT 1
            FROM dbo.ca_ban_ve WITH (UPDLOCK, HOLDLOCK)
            WHERE nhan_vien_id = @nhan_vien_id
              AND dong_ca_luc IS NULL
        )
        BEGIN
            THROW 50004, N'Nhân viên đang có ca chưa đóng!', 1;
        END;

        -- 5. Tạo ca bán vé mới
        INSERT INTO dbo.ca_ban_ve (
            nhan_vien_id,
            ga_id,
            mo_ca_luc,
            tien_dau_ca,
            trang_thai
        )
        VALUES (
            @nhan_vien_id,
            @ga_id,
            SYSDATETIMEOFFSET(),
            @tien_dau_ca,
            'DANG_MO'
        );

        -- 6. Trả về mã ca vừa tạo
        DECLARE @ma_ca BIGINT = SCOPE_IDENTITY();

        COMMIT TRANSACTION;

        SELECT
            @ma_ca AS MaCa,
            N'Mở ca thành công!' AS ThongBao;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO

SELECT
    name,
    create_date,
    modify_date
FROM sys.procedures
WHERE name = 'sp_mo_ca';
GO

--Kiểm thử
--Kiểm thử mở ca thành công
EXEC dbo.sp_mo_ca
    @nhan_vien_id = 1,
    @ga_id = 5,
    @tien_dau_ca = 500000;
GO
--Kiểm tra dữ liệu đã thêm
SELECT *
FROM dbo.ca_ban_ve
WHERE nhan_vien_id = 1
ORDER BY id DESC;
GO
--Kiểm thử mở ca lần thứ hai và có lỗi vì có ca chx đóng
EXEC dbo.sp_mo_ca
    @nhan_vien_id = 1,
    @ga_id = 5,
    @tien_dau_ca = 300000;
GO


--sp đóng ca



CREATE OR ALTER PROCEDURE dbo.sp_dong_ca
    @ca_id BIGINT,
    @tien_kiem_dem DECIMAL(18,0),
    @phuong_thuc_tien_mat VARCHAR(30),
    @trang_thai_thanh_cong VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @tien_dau_ca DECIMAL(18,0);
        DECLARE @tong_thu DECIMAL(18,0);
        DECLARE @tong_hoan DECIMAL(18,0);
        DECLARE @tien_ky_vong DECIMAL(18,0);
        DECLARE @chenh_lech DECIMAL(18,0);

        -- 1. Kiểm tra tiền kiểm đếm
        IF @tien_kiem_dem IS NULL OR @tien_kiem_dem < 0
            THROW 50011, N'Tiền kiểm đếm không hợp lệ!', 1;

        -- 2. Kiểm tra ca và khóa bản ghi
        SELECT @tien_dau_ca = tien_dau_ca
        FROM dbo.ca_ban_ve WITH (UPDLOCK, HOLDLOCK)
        WHERE id = @ca_id
          AND trang_thai = 'DANG_MO'
          AND dong_ca_luc IS NULL;

        IF @tien_dau_ca IS NULL
            THROW 50012, N'Ca không tồn tại hoặc đã đóng!', 1;

        -- 3. Tính tổng tiền thu mặt thành công
        SELECT @tong_thu = ISNULL(SUM(so_tien), 0)
        FROM dbo.thanh_toan
        WHERE ca_ban_ve_id = @ca_id
          AND phuong_thuc = @phuong_thuc_tien_mat
          AND trang_thai = @trang_thai_thanh_cong;

        -- 4. Tính tổng tiền hoàn vé
        SELECT @tong_hoan = ISNULL(SUM(tien_hoan_tra), 0)
        FROM dbo.yeu_cau_hoan_doi
        WHERE ca_ban_ve_id = @ca_id
          AND loai_yeu_cau = 'HOAN_VE';

        -- 5. Tính tiền kỳ vọng
        SET @tien_ky_vong =
            @tien_dau_ca + @tong_thu - @tong_hoan;

        -- 6. Tính chênh lệch
        SET @chenh_lech =
            @tien_kiem_dem - @tien_ky_vong;

        -- 7. Cập nhật ca
        UPDATE dbo.ca_ban_ve
        SET tien_kiem_dem = @tien_kiem_dem,
            chenh_lech = @chenh_lech,
            dong_ca_luc = SYSDATETIMEOFFSET(),
            trang_thai = 'DA_DONG'
        WHERE id = @ca_id;

        COMMIT TRANSACTION;

        -- 8. Trả kết quả
        SELECT
            @ca_id AS MaCa,
            @tien_dau_ca AS TienDauCa,
            @tong_thu AS TongThu,
            @tong_hoan AS TongHoan,
            @tien_ky_vong AS TienKyVong,
            @tien_kiem_dem AS TienKiemDem,
            @chenh_lech AS ChenhLech,
            N'DA_DONG' AS TrangThai,
            N'Đóng ca thành công!' AS ThongBao;

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
GO


--Kiểm thử
EXEC dbo.sp_dong_ca
    @ca_id = 1,
    @tien_kiem_dem = 2390000,
    @phuong_thuc_tien_mat = 'TIEN_MAT',
    @trang_thai_thanh_cong = 'THANH_CONG';
GO
--ktra dữ liệu sau khi đóng ca
SELECT *
FROM dbo.ca_ban_ve
WHERE id = 1;
GO

--sp3 Giải phóng hết hạn



CREATE OR ALTER PROCEDURE dbo.sp_giai_phong_het_han
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @thoi_diem_hien_tai DATETIMEOFFSET(0);
        DECLARE @so_don INT = 0;
        DECLARE @so_ve INT = 0;
        DECLARE @so_khoa INT = 0;

        SET @thoi_diem_hien_tai = SYSDATETIMEOFFSET();

        -- 1. Lưu danh sách đơn đã hết hạn
        DECLARE @DonHetHan TABLE (
            id BIGINT PRIMARY KEY
        );

        INSERT INTO @DonHetHan(id)
        SELECT id
        FROM dbo.don_dat_ve WITH (UPDLOCK, ROWLOCK)
        WHERE trang_thai = 'GIU_CHO'
          AND het_han_luc < @thoi_diem_hien_tai;

        SET @so_don = @@ROWCOUNT;

        -- 2. Chuyển các vé con sang HET_HAN
        UPDATE v
        SET trang_thai = 'HET_HAN'
        FROM dbo.ve v
        INNER JOIN @DonHetHan d
            ON v.don_dat_ve_id = d.id
        WHERE v.trang_thai = 'GIU_CHO';

        SET @so_ve = @@ROWCOUNT;

        -- 3. Xóa các khóa giữ chỗ theo đoạn
        DELETE g
        FROM dbo.giu_cho_doan g
        INNER JOIN dbo.ve v
            ON g.ve_id = v.id
        INNER JOIN @DonHetHan d
            ON v.don_dat_ve_id = d.id;

        SET @so_khoa = @@ROWCOUNT;

        -- 4. Cập nhật trạng thái đơn
        UPDATE dv
        SET trang_thai = 'HET_HAN'
        FROM dbo.don_dat_ve dv
        INNER JOIN @DonHetHan d
            ON dv.id = d.id;

        COMMIT TRANSACTION;

        -- 5. Trả kết quả
        SELECT
            @so_don AS SoDonHetHan,
            @so_ve AS SoVeHetHan,
            @so_khoa AS SoKhoaDaGiaiPhong,
            @thoi_diem_hien_tai AS ThoiDiemXuLy,
            N'Giải phóng thành công!'
                AS ThongBao;

    END TRY
    BEGIN CATCH

        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;

    END CATCH
END;
GO

--Kiểm thử
--Lần1
EXEC dbo.sp_giai_phong_het_han;
GO


-- Kiểm tra các đơn hết hạn
SELECT *
FROM dbo.don_dat_ve
WHERE trang_thai = 'HET_HAN';
GO

-- Kiểm tra vé hết hạn
SELECT *
FROM dbo.ve
WHERE trang_thai = 'HET_HAN';
GO

-- Kiểm tra khóa giữ chỗ
SELECT g.*
FROM dbo.giu_cho_doan g
INNER JOIN dbo.ve v
    ON g.ve_id = v.id
WHERE v.trang_thai = 'HET_HAN';
GO

--Lần 2 sau khi đã set dữ liệu
EXEC dbo.sp_giai_phong_het_han;
GO
