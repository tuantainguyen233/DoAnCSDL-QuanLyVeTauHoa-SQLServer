-- Stored Procedure: dbo.sp_dong_ca
-- Mô tả: Đóng ca bán vé tại quầy, tự động đối soát tiền mặt dự kiến và ghi nhận chênh lệch.

USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_dong_ca
    @ca_ban_ve_id       BIGINT,
    @tien_kiem_dem      DECIMAL(18,0),
    @nguoi_thuc_hien_id BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @nhan_vien_id          BIGINT;
    DECLARE @ga_id                 BIGINT;
    DECLARE @mo_ca_luc             DATETIMEOFFSET(0);
    DECLARE @tien_dau_ca           DECIMAL(18,0);
    DECLARE @trang_thai_ca         VARCHAR(20);
    DECLARE @session_user_id       BIGINT;

    DECLARE @tong_thu_tien_mat     DECIMAL(18,0) = 0;
    DECLARE @tong_tien_hoan_tra    DECIMAL(18,0) = 0;
    DECLARE @tong_chenh_lech_doi   DECIMAL(18,0) = 0;
    DECLARE @tien_he_thong_du_kien DECIMAL(18,0);
    DECLARE @chenh_lech            DECIMAL(18,0);
    DECLARE @now                   DATETIMEOFFSET(0);

    -- 1. Kiểm tra đầu vào
    IF @ca_ban_ve_id IS NULL
       OR @tien_kiem_dem IS NULL
       OR @tien_kiem_dem < 0
    BEGIN
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Tham số đóng ca không hợp lệ (@ca_ban_ve_id bắt buộc và @tien_kiem_dem >= 0).', 1;
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 2. Khóa ca bán vé & kiểm tra trạng thái DANG_MO
        SELECT
            @nhan_vien_id  = cbv.nhan_vien_id,
            @ga_id         = cbv.ga_id,
            @mo_ca_luc     = cbv.mo_ca_luc,
            @tien_dau_ca   = cbv.tien_dau_ca,
            @trang_thai_ca = cbv.trang_thai
        FROM dbo.ca_ban_ve AS cbv WITH (UPDLOCK, ROWLOCK)
        WHERE cbv.id = @ca_ban_ve_id;

        IF @trang_thai_ca IS NULL OR @trang_thai_ca <> 'DANG_MO'
        BEGIN
            THROW 50021, N'[ERR_CA_KHONG_HOP_LE] Ca bán vé không tồn tại hoặc đã được đóng (DA_DONG).', 1;
        END;

        -- 3. Gán ngữ cảnh Audit Log
        SET @session_user_id = COALESCE(@nguoi_thuc_hien_id, @nhan_vien_id);

        EXEC sys.sp_set_session_context
            @key       = N'nguoi_thuc_hien_id',
            @value     = @session_user_id,
            @read_only = 0;

        -- 4. Tính đối soát tiền mặt trong ca (lọc cứng TIEN_MAT + THANH_CONG)
        SELECT @tong_thu_tien_mat = ISNULL(SUM(tt.so_tien), 0)
        FROM dbo.thanh_toan AS tt
        WHERE tt.ca_ban_ve_id = @ca_ban_ve_id
          AND tt.phuong_thuc  = 'TIEN_MAT'
          AND tt.trang_thai   = 'THANH_CONG';

        SELECT
            @tong_tien_hoan_tra  = ISNULL(SUM(CASE WHEN yc.loai_yeu_cau = 'HOAN_VE' THEN yc.tien_hoan_tra   ELSE 0 END), 0),
            @tong_chenh_lech_doi = ISNULL(SUM(CASE WHEN yc.loai_yeu_cau = 'DOI_VE'  THEN yc.tien_chenh_lech ELSE 0 END), 0)
        FROM dbo.yeu_cau_hoan_doi AS yc
        WHERE yc.ca_ban_ve_id = @ca_ban_ve_id
          AND yc.trang_thai   = 'DA_DUYET';

        SET @tien_he_thong_du_kien = @tien_dau_ca
                                   + @tong_thu_tien_mat
                                   - @tong_tien_hoan_tra
                                   + @tong_chenh_lech_doi;
        SET @chenh_lech = @tien_kiem_dem - @tien_he_thong_du_kien;
        SET @now        = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');

        IF @now < @mo_ca_luc
            SET @now = @mo_ca_luc;

        -- 5. Cập nhật trạng thái đóng ca & Commit
        UPDATE dbo.ca_ban_ve
        SET dong_ca_luc   = @now,
            tien_kiem_dem = @tien_kiem_dem,
            chenh_lech    = @chenh_lech,
            trang_thai    = 'DA_DONG'
        WHERE id = @ca_ban_ve_id;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    -- 6. Trả kết quả đối soát ca
    SELECT
        cbv.id                 AS ca_ban_ve_id,
        cbv.nhan_vien_id,
        cbv.ga_id,
        cbv.mo_ca_luc,
        cbv.dong_ca_luc,
        cbv.tien_dau_ca,
        @tien_he_thong_du_kien AS tien_he_thong_du_kien,
        cbv.tien_kiem_dem,
        cbv.chenh_lech,
        cbv.trang_thai
    FROM dbo.ca_ban_ve AS cbv
    WHERE cbv.id = @ca_ban_ve_id;
END;
GO
