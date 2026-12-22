-- Stored Procedure: dbo.sp_giai_phong_het_han
-- Mô tả: Giải phóng theo lô các đơn GIU_CHO quá hạn TTL, chuyển đơn & toàn bộ vé con sang HET_HAN và xóa giu_cho_doan.

USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_giai_phong_het_han
    @batch_size         INT    = 200,
    @nguoi_thuc_hien_id BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @now            DATETIMEOFFSET(0);
    DECLARE @so_don_het_han INT = 0;
    DECLARE @so_ve_het_han  INT = 0;
    DECLARE @so_doan_da_xoa INT = 0;

    DECLARE @don_het_han TABLE (
        don_dat_ve_id BIGINT NOT NULL PRIMARY KEY
    );

    -- 1. Kiểm tra đầu vào
    IF @batch_size IS NULL OR @batch_size < 1
    BEGIN
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] @batch_size phải là số nguyên dương (>= 1).', 1;
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 2. Gán ngữ cảnh Audit Log
        EXEC sys.sp_set_session_context
            @key       = N'nguoi_thuc_hien_id',
            @value     = @nguoi_thuc_hien_id,
            @read_only = 0;

        SET @now = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');

        -- 3. Chọn lô đơn GIU_CHO đã quá hạn TTL (READPAST tránh chặn giao dịch thanh toán đang chạy)
        INSERT INTO @don_het_han (don_dat_ve_id)
        SELECT TOP (@batch_size) d.id
        FROM dbo.don_dat_ve AS d WITH (UPDLOCK, ROWLOCK, READPAST)
        WHERE d.trang_thai  = 'GIU_CHO'
          AND d.het_han_luc <= @now
        ORDER BY d.het_han_luc ASC, d.id ASC;

        -- 4. Chuyển trạng thái đơn & toàn bộ vé con (kể cả trẻ em < 6 tuổi) sang HET_HAN, xóa giu_cho_doan
        IF EXISTS (SELECT 1 FROM @don_het_han)
        BEGIN
            UPDATE d
            SET d.trang_thai = 'HET_HAN'
            FROM dbo.don_dat_ve AS d
            JOIN @don_het_han   AS h ON h.don_dat_ve_id = d.id
            WHERE d.trang_thai = 'GIU_CHO';

            SET @so_don_het_han = @@ROWCOUNT;

            UPDATE v
            SET v.trang_thai = 'HET_HAN'
            FROM dbo.ve       AS v
            JOIN @don_het_han AS h ON h.don_dat_ve_id = v.don_dat_ve_id
            WHERE v.trang_thai = 'GIU_CHO';

            SET @so_ve_het_han = @@ROWCOUNT;

            DELETE gcd
            FROM dbo.giu_cho_doan AS gcd
            JOIN dbo.ve           AS v ON v.id            = gcd.ve_id
            JOIN @don_het_han     AS h ON h.don_dat_ve_id = v.don_dat_ve_id;

            SET @so_doan_da_xoa = @@ROWCOUNT;
        END;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    -- 5. Trả kết quả tổng hợp
    SELECT
        @so_don_het_han AS so_don_het_han,
        @so_ve_het_han  AS so_ve_het_han,
        @so_doan_da_xoa AS so_doan_da_xoa,
        @now            AS thoi_diem_xu_ly;
END;
GO
