-- Stored Procedure: dbo.sp_mo_ca
-- Mô tả: Mở ca bán vé tại quầy cho nhân viên, chống mở trùng ca DANG_MO (BR14).

USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_mo_ca
    @nhan_vien_id       BIGINT,
    @ga_id              BIGINT,
    @tien_dau_ca        DECIMAL(18,0) = 0,
    @nguoi_thuc_hien_id BIGINT        = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @vai_tro_nv      VARCHAR(10);
    DECLARE @trang_thai_nv   VARCHAR(20);
    DECLARE @trang_thai_ga   VARCHAR(20);
    DECLARE @session_user_id BIGINT;
    DECLARE @now             DATETIMEOFFSET(0);
    DECLARE @ca_ban_ve_id    BIGINT;

    -- 1. Kiểm tra đầu vào
    IF @nhan_vien_id IS NULL
       OR @ga_id IS NULL
       OR @tien_dau_ca IS NULL
       OR @tien_dau_ca < 0
    BEGIN
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Tham số mở ca không hợp lệ (@nhan_vien_id, @ga_id bắt buộc và @tien_dau_ca >= 0).', 1;
    END;

    SET @session_user_id = COALESCE(@nguoi_thuc_hien_id, @nhan_vien_id);

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 2. Gán ngữ cảnh Audit Log
        EXEC sys.sp_set_session_context
            @key       = N'nguoi_thuc_hien_id',
            @value     = @session_user_id,
            @read_only = 0;

        -- 3. Kiểm tra nhân viên & ga tàu đang HOAT_DONG
        SELECT
            @vai_tro_nv    = nd.vai_tro,
            @trang_thai_nv = nd.trang_thai
        FROM dbo.nguoi_dung AS nd
        WHERE nd.id = @nhan_vien_id;

        IF @trang_thai_nv IS NULL
        BEGIN
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy tài khoản nhân viên theo @nhan_vien_id.', 1;
        END;

        IF @trang_thai_nv <> 'HOAT_DONG'
        BEGIN
            THROW 50009, N'[ERR_TRANG_THAI_KHONG_HOP_LE] Tài khoản nhân viên hiện không ở trạng thái HOAT_DONG.', 1;
        END;

        IF @vai_tro_nv NOT IN ('A01', 'A03')
        BEGIN
            THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Tài khoản không có vai trò phù hợp để mở ca bán vé tại quầy.', 1;
        END;

        SELECT @trang_thai_ga = g.trang_thai
        FROM dbo.ga_tau AS g
        WHERE g.id = @ga_id;

        IF @trang_thai_ga IS NULL
        BEGIN
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy ga tàu theo @ga_id.', 1;
        END;

        IF @trang_thai_ga <> 'HOAT_DONG'
        BEGIN
            THROW 50009, N'[ERR_TRANG_THAI_KHONG_HOP_LE] Ga tàu hiện không ở trạng thái HOAT_DONG.', 1;
        END;

        -- 4. Khóa chống mở trùng ca DANG_MO (BR14)
        IF EXISTS (
            SELECT 1
            FROM dbo.ca_ban_ve AS cbv WITH (UPDLOCK, HOLDLOCK)
            WHERE cbv.nhan_vien_id = @nhan_vien_id
              AND cbv.trang_thai   = 'DANG_MO'
        )
        BEGIN
            THROW 50020, N'[ERR_CA_DA_MO] Nhân viên hiện đã có một ca bán vé đang mở (DANG_MO).', 1;
        END;

        -- 5. Tạo ca bán vé mới & Commit
        SET @now = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');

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
            @now,
            @tien_dau_ca,
            'DANG_MO'
        );

        SET @ca_ban_ve_id = SCOPE_IDENTITY();

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        DECLARE @err_num INT = ERROR_NUMBER();

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        IF @err_num IN (2601, 2627)
        BEGIN
            THROW 50020, N'[ERR_CA_DA_MO] Nhân viên đã có một ca bán vé đang mở đồng thời (vi phạm uq_ca_ban_ve_dang_mo).', 1;
        END;

        THROW;
    END CATCH;

    -- 6. Trả kết quả ca vừa mở
    SELECT
        cbv.id AS ca_ban_ve_id,
        cbv.nhan_vien_id,
        cbv.ga_id,
        cbv.mo_ca_luc,
        cbv.tien_dau_ca,
        cbv.trang_thai
    FROM dbo.ca_ban_ve AS cbv
    WHERE cbv.id = @ca_ban_ve_id;
END;
GO
