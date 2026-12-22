-- Stored Procedure: dbo.sp_hoan_ve
-- Mô tả: Hoàn vé đã xuất, tính phí phạt, giải phóng đoạn chỗ ngồi và ghi chứng từ hoàn vé.

USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_hoan_ve
    @ve_id              BIGINT,
    @ly_do              NVARCHAR(255) = NULL,
    @nhan_vien_duyet_id BIGINT        = NULL,
    @ca_ban_ve_id       BIGINT        = NULL,
    @nguoi_thuc_hien_id BIGINT        = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @don_dat_ve_id    BIGINT;
    DECLARE @don_locked       BIT = 0;
    DECLARE @ma_ve            VARCHAR(30);
    DECLARE @chuyen_tau_id    BIGINT;
    DECLARE @thu_tu_ga_di     INT;
    DECLARE @doi_tuong_id     BIGINT;
    DECLARE @gia_ve           DECIMAL(18,0);
    DECLARE @trang_thai_ve    VARCHAR(20);

    DECLARE @nv_duyet_id      BIGINT;
    DECLARE @session_user_id  BIGINT;
    DECLARE @so_tre_em_duoi_6 INT = 0;
    DECLARE @so_nguoi_di_kem  INT = 0;

    DECLARE @now              DATETIMEOFFSET(0);
    DECLARE @gio_di           DATETIMEOFFSET(0);
    DECLARE @so_phut_con_lai  DECIMAL(18,4);

    DECLARE @ty_le_phi        DECIMAL(5,2);
    DECLARE @phi_phat         DECIMAL(18,0);
    DECLARE @tien_hoan_tra    DECIMAL(18,0);
    DECLARE @yeu_cau_id       BIGINT;

    -- 1. Kiểm tra đầu vào
    SET @ly_do           = NULLIF(LTRIM(RTRIM(@ly_do)), N'');
    SET @nv_duyet_id     = COALESCE(@nhan_vien_duyet_id, @nguoi_thuc_hien_id);
    SET @session_user_id = COALESCE(@nguoi_thuc_hien_id, @nhan_vien_duyet_id);

    IF @ve_id IS NULL
    BEGIN
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Phải cung cấp @ve_id hợp lệ để hoàn vé.', 1;
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 2. Gán ngữ cảnh người thực hiện
        EXEC sys.sp_set_session_context
            @key       = N'nguoi_thuc_hien_id',
            @value     = @session_user_id,
            @read_only = 0;

        -- 3. Khóa dữ liệu & kiểm tra điều kiện hoàn vé
        SELECT @don_dat_ve_id = v.don_dat_ve_id
        FROM dbo.ve AS v
        WHERE v.id = @ve_id;

        IF @don_dat_ve_id IS NULL
        BEGIN
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy vé theo @ve_id đã cung cấp.', 1;
        END;

        SELECT @don_locked = 1
        FROM dbo.don_dat_ve AS d WITH (UPDLOCK, ROWLOCK)
        WHERE d.id = @don_dat_ve_id;

        SELECT
            @ma_ve         = v.ma_ve,
            @chuyen_tau_id = v.chuyen_tau_id,
            @thu_tu_ga_di  = v.thu_tu_ga_di,
            @doi_tuong_id  = v.doi_tuong_id,
            @gia_ve        = v.gia_ve,
            @trang_thai_ve = v.trang_thai
        FROM dbo.ve AS v WITH (UPDLOCK, ROWLOCK)
        WHERE v.id = @ve_id;

        IF @ma_ve IS NULL
        BEGIN
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy vé theo @ve_id đã cung cấp.', 1;
        END;

        IF @trang_thai_ve = 'DA_SOAT'
        BEGIN
            THROW 50005, N'[ERR_VE_DA_SOAT] Vé đã được soát lên tàu, không thể thực hiện hoàn vé.', 1;
        END;

        IF @trang_thai_ve <> 'DA_XUAT'
        BEGIN
            THROW 50009, N'[ERR_TRANG_THAI_KHONG_HOP_LE] Chỉ cho phép hoàn vé đang ở trạng thái DA_XUAT.', 1;
        END;

        IF @ca_ban_ve_id IS NOT NULL
        BEGIN
            IF NOT EXISTS (
                SELECT 1
                FROM dbo.ca_ban_ve AS cbv
                WHERE cbv.id         = @ca_ban_ve_id
                  AND cbv.trang_thai = 'DANG_MO'
            )
            BEGIN
                THROW 50021, N'[ERR_CA_KHONG_HOP_LE] Ca bán vé không tồn tại hoặc đã đóng (không ở trạng thái DANG_MO).', 1;
            END;
        END;

        IF @nv_duyet_id IS NOT NULL
        BEGIN
            IF NOT EXISTS (
                SELECT 1
                FROM dbo.nguoi_dung AS nd
                WHERE nd.id = @nv_duyet_id
            )
            BEGIN
                THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy tài khoản nhân viên duyệt hoàn vé.', 1;
            END;
        END;

        SELECT
            @so_tre_em_duoi_6 = ISNULL(SUM(CASE WHEN dt.ma_doi_tuong = 'TRE_EM_DUOI_6' THEN 1 ELSE 0 END), 0),
            @so_nguoi_di_kem  = ISNULL(SUM(CASE WHEN dt.ma_doi_tuong NOT IN ('TRE_EM_6_10', 'TRE_EM_DUOI_6') THEN 1 ELSE 0 END), 0)
        FROM dbo.ve              AS v
        JOIN dbo.doi_tuong_khach AS dt ON dt.id = v.doi_tuong_id
        WHERE v.don_dat_ve_id = @don_dat_ve_id
          AND v.chuyen_tau_id = @chuyen_tau_id
          AND v.id            <> @ve_id
          AND v.trang_thai IN ('GIU_CHO', 'DA_XUAT', 'DA_SOAT');

        IF @so_tre_em_duoi_6 > @so_nguoi_di_kem
        BEGIN
            THROW 50006, N'[ERR_VI_PHAM_TRE_EM_BR09] Không thể hoàn vé người đi kèm khi trong đơn vẫn còn vé trẻ em dưới 6 tuổi hiệu lực (phải hoàn vé trẻ em trước).', 1;
        END;

        -- 4. Kiểm tra mốc thời gian & tính phí hoàn vé
        SET @now = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');

        SELECT @gio_di = ltg.gio_di
        FROM dbo.lich_trinh_ga AS ltg
        WHERE ltg.chuyen_tau_id = @chuyen_tau_id
          AND ltg.thu_tu_dung   = @thu_tu_ga_di;

        IF @gio_di IS NULL
        BEGIN
            THROW 50003, N'[ERR_QUA_HAN_HOAN_4H] Không xác định được giờ tàu khởi hành tại ga đi của vé.', 1;
        END;

        SET @so_phut_con_lai = DATEDIFF(SECOND, @now, @gio_di) / 60.0;

        IF @so_phut_con_lai < 240.0
        BEGIN
            THROW 50003, N'[ERR_QUA_HAN_HOAN_4H] Đã quá hạn hoàn vé: chỉ cho phép hoàn trước giờ tàu chạy tại ga đi ít nhất 4 giờ.', 1;
        END;

        IF @so_phut_con_lai < 1440.0
        BEGIN
            SET @ty_le_phi = 20.00;
        END
        ELSE
        BEGIN
            SET @ty_le_phi = 10.00;
        END;

        SET @phi_phat      = CAST(ROUND(@gia_ve * @ty_le_phi / 100.0, -3) AS DECIMAL(18,0));
        SET @tien_hoan_tra = @gia_ve - @phi_phat;

        -- 5. Ghi dữ liệu & Commit
        UPDATE dbo.ve
        SET trang_thai = 'DA_HUY'
        WHERE id = @ve_id;

        DELETE FROM dbo.giu_cho_doan
        WHERE ve_id = @ve_id;

        INSERT INTO dbo.yeu_cau_hoan_doi (
            ve_cu_id,
            ve_moi_id,
            nhan_vien_duyet_id,
            ca_ban_ve_id,
            loai_yeu_cau,
            trang_thai,
            ty_le_phi,
            phi_phat,
            tien_hoan_tra,
            tien_chenh_lech,
            ly_do,
            thuc_hien_luc
        )
        VALUES (
            @ve_id,
            NULL,
            @nv_duyet_id,
            @ca_ban_ve_id,
            'HOAN_VE',
            'DA_DUYET',
            @ty_le_phi,
            @phi_phat,
            @tien_hoan_tra,
            0,
            @ly_do,
            @now
        );

        SET @yeu_cau_id = SCOPE_IDENTITY();

        IF NOT EXISTS (
            SELECT 1
            FROM dbo.ve AS v
            WHERE v.don_dat_ve_id = @don_dat_ve_id
              AND v.trang_thai IN ('GIU_CHO', 'DA_XUAT', 'DA_SOAT')
        )
        BEGIN
            UPDATE dbo.don_dat_ve
            SET trang_thai = 'DA_HUY'
            WHERE id = @don_dat_ve_id;
        END;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    -- 6. Trả kết quả
    SELECT
        yc.id           AS yeu_cau_id,
        yc.ve_cu_id,
        v.ma_ve,
        v.don_dat_ve_id,
        yc.loai_yeu_cau,
        yc.ty_le_phi,
        yc.phi_phat,
        yc.tien_hoan_tra,
        yc.tien_chenh_lech,
        v.trang_thai    AS trang_thai_ve,
        d.trang_thai    AS trang_thai_don,
        yc.thuc_hien_luc
    FROM dbo.yeu_cau_hoan_doi AS yc
    JOIN dbo.ve               AS v ON v.id = yc.ve_cu_id
    JOIN dbo.don_dat_ve       AS d ON d.id = v.don_dat_ve_id
    WHERE yc.id = @yeu_cau_id;
END;
GO