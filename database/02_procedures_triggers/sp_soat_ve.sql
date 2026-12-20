-- Stored Procedure: dbo.sp_soat_ve
-- Mô tả: Soát vé lên tàu, chuyển trạng thái DA_XUAT sang DA_SOAT và ghi nhận thời điểm soát.

USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_soat_ve
    @ve_id              BIGINT      = NULL,
    @ma_ve              VARCHAR(30) = NULL,
    @nguoi_thuc_hien_id BIGINT      = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @target_ve_id      BIGINT;
    DECLARE @ma_ve_db          VARCHAR(30);
    DECLARE @chuyen_tau_id     BIGINT;
    DECLARE @trang_thai_ve     VARCHAR(20);
    DECLARE @trang_thai_chuyen VARCHAR(20);
    DECLARE @now               DATETIMEOFFSET(0);

    -- 1. Kiểm tra đầu vào
    SET @ma_ve = NULLIF(LTRIM(RTRIM(@ma_ve)), '');

    IF @ve_id IS NULL AND @ma_ve IS NULL
    BEGIN
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Phải cung cấp ít nhất @ve_id hoặc @ma_ve hợp lệ để soát vé.', 1;
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 2. Gán ngữ cảnh người thực hiện
        EXEC sys.sp_set_session_context
            @key       = N'nguoi_thuc_hien_id',
            @value     = @nguoi_thuc_hien_id,
            @read_only = 0;

        -- 3. Khóa dữ liệu & kiểm tra trạng thái
        IF @ve_id IS NOT NULL
        BEGIN
            SELECT
                @target_ve_id  = v.id,
                @ma_ve_db      = v.ma_ve,
                @chuyen_tau_id = v.chuyen_tau_id,
                @trang_thai_ve = v.trang_thai
            FROM dbo.ve AS v WITH (UPDLOCK, ROWLOCK)
            WHERE v.id = @ve_id;

            IF @target_ve_id IS NOT NULL AND @ma_ve IS NOT NULL AND @ma_ve_db <> @ma_ve
            BEGIN
                SET @target_ve_id = NULL;
            END;
        END
        ELSE
        BEGIN
            SELECT
                @target_ve_id  = v.id,
                @ma_ve_db      = v.ma_ve,
                @chuyen_tau_id = v.chuyen_tau_id,
                @trang_thai_ve = v.trang_thai
            FROM dbo.ve AS v WITH (UPDLOCK, ROWLOCK)
            WHERE v.ma_ve = @ma_ve;
        END;

        IF @target_ve_id IS NULL
        BEGIN
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy vé khớp với thông tin đã cung cấp.', 1;
        END;

        IF @trang_thai_ve = 'DA_SOAT'
        BEGIN
            THROW 50005, N'[ERR_VE_DA_SOAT] Vé đã được soát trước đó, không thể soát lại.', 1;
        END;

        IF @trang_thai_ve <> 'DA_XUAT'
        BEGIN
            THROW 50009, N'[ERR_TRANG_THAI_KHONG_HOP_LE] Chỉ cho phép soát vé ở trạng thái DA_XUAT.', 1;
        END;

        SELECT @trang_thai_chuyen = ct.trang_thai
        FROM dbo.chuyen_tau AS ct
        WHERE ct.id = @chuyen_tau_id;

        IF @trang_thai_chuyen = 'DA_HUY'
        BEGIN
            THROW 50009, N'[ERR_TRANG_THAI_KHONG_HOP_LE] Chuyến tàu đã bị hủy, không thể soát vé.', 1;
        END;

        -- 4. Ghi dữ liệu, trả kết quả & Commit
        SET @now = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');

        UPDATE dbo.ve
        SET trang_thai  = 'DA_SOAT',
            soat_ve_luc = @now
        WHERE id = @target_ve_id;

        SELECT
            v.id            AS ve_id,
            v.ma_ve,
            v.don_dat_ve_id,
            v.chuyen_tau_id,
            ct.mac_tau,
            v.ho_ten_hk,
            v.loai_giay_to,
            v.so_giay_to,
            v.ga_di_id,
            v.ga_den_id,
            v.cho_ngoi_id,
            v.trang_thai,
            v.soat_ve_luc
        FROM dbo.ve         AS v
        JOIN dbo.chuyen_tau AS ct ON ct.id = v.chuyen_tau_id
        WHERE v.id = @target_ve_id;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
