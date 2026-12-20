-- Stored Procedure: dbo.sp_xac_nhan_thanh_toan
-- Mô tả: Xác nhận thanh toán đơn đặt vé (idempotent), phát hành vé và khóa vĩnh viễn chỗ ngồi.

USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_xac_nhan_thanh_toan
    @don_dat_ve_id      BIGINT,
    @phuong_thuc        VARCHAR(30),
    @so_tien            DECIMAL(18,0),
    @request_key        VARCHAR(100),
    @ca_ban_ve_id       BIGINT = NULL,
    @nguoi_thuc_hien_id BIGINT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ma_don         VARCHAR(30);
    DECLARE @kenh_ban       VARCHAR(20);
    DECLARE @tong_tien      DECIMAL(18,0);
    DECLARE @het_han_luc    DATETIMEOFFSET(0);
    DECLARE @trang_thai_don VARCHAR(20);

    DECLARE @tt_id          BIGINT;
    DECLARE @tt_don_id      BIGINT;
    DECLARE @tt_trang_thai  VARCHAR(20);

    DECLARE @thanh_toan_id  BIGINT;
    DECLARE @da_xu_ly_truoc BIT = 0;
    DECLARE @now            DATETIMEOFFSET(0);

    -- 1. Kiểm tra đầu vào
    SET @phuong_thuc = NULLIF(LTRIM(RTRIM(@phuong_thuc)), '');
    SET @request_key = NULLIF(LTRIM(RTRIM(@request_key)), '');

    IF @don_dat_ve_id IS NULL
    BEGIN
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Phải cung cấp @don_dat_ve_id hợp lệ.', 1;
    END;

    IF @phuong_thuc IS NULL
       OR @phuong_thuc NOT IN ('TIEN_MAT', 'VIETQR', 'CHUYEN_KHOAN', 'THE_NGAN_HANG')
    BEGIN
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Phương thức thanh toán không hợp lệ (chỉ chấp nhận TIEN_MAT, VIETQR, CHUYEN_KHOAN, THE_NGAN_HANG).', 1;
    END;

    IF @so_tien IS NULL OR @so_tien < 0
    BEGIN
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Số tiền thanh toán không được NULL hoặc âm.', 1;
    END;

    IF @request_key IS NULL
    BEGIN
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Phải cung cấp @request_key không rỗng.', 1;
    END;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 2. Gán ngữ cảnh người thực hiện
        EXEC sys.sp_set_session_context
            @key       = N'nguoi_thuc_hien_id',
            @value     = @nguoi_thuc_hien_id,
            @read_only = 0;

        -- 3. Khóa đơn đặt vé & kiểm tra idempotency
        SELECT
            @ma_don         = d.ma_don,
            @kenh_ban       = d.kenh_ban,
            @tong_tien      = d.tong_tien,
            @het_han_luc    = d.het_han_luc,
            @trang_thai_don = d.trang_thai
        FROM dbo.don_dat_ve AS d WITH (UPDLOCK, ROWLOCK)
        WHERE d.id = @don_dat_ve_id;

        IF @ma_don IS NULL
        BEGIN
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy đơn đặt vé theo mã đã cung cấp.', 1;
        END;

        SELECT
            @tt_id         = tt.id,
            @tt_don_id     = tt.don_dat_ve_id,
            @tt_trang_thai = tt.trang_thai
        FROM dbo.thanh_toan AS tt
        WHERE tt.request_key = @request_key;

        IF @tt_id IS NOT NULL
        BEGIN
            IF @tt_don_id <> @don_dat_ve_id
            BEGIN
                THROW 50004, N'[ERR_TRUNG_REQUEST_KEY] request_key đã được sử dụng cho một đơn đặt vé khác.', 1;
            END;

            IF @tt_trang_thai <> 'THANH_CONG'
            BEGIN
                THROW 50009, N'[ERR_TRANG_THAI_KHONG_HOP_LE] Chứng từ thanh toán ứng với request_key này không ở trạng thái THANH_CONG.', 1;
            END;

            SET @thanh_toan_id  = @tt_id;
            SET @da_xu_ly_truoc = 1;

            COMMIT TRANSACTION;
        END
        ELSE
        BEGIN
            -- 4. Kiểm tra trạng thái đơn, ca bán vé, hạn TTL & số tiền
            IF @trang_thai_don = 'HET_HAN'
            BEGIN
                THROW 50002, N'[ERR_HET_HAN_TTL] Đơn đặt vé đã ở trạng thái hết hạn giữ chỗ (HET_HAN).', 1;
            END;

            IF @trang_thai_don <> 'GIU_CHO'
            BEGIN
                THROW 50009, N'[ERR_TRANG_THAI_KHONG_HOP_LE] Chỉ cho phép thanh toán đơn đặt vé đang ở trạng thái GIU_CHO.', 1;
            END;

            IF @kenh_ban = 'TAI_QUAY' OR @ca_ban_ve_id IS NOT NULL
            BEGIN
                IF @ca_ban_ve_id IS NULL
                   OR NOT EXISTS (
                       SELECT 1
                       FROM dbo.ca_ban_ve AS cbv
                       WHERE cbv.id         = @ca_ban_ve_id
                         AND cbv.trang_thai = 'DANG_MO'
                   )
                BEGIN
                    THROW 50021, N'[ERR_CA_KHONG_HOP_LE] Ca bán vé không hợp lệ: thiếu @ca_ban_ve_id cho kênh TAI_QUAY, ca không tồn tại hoặc đã đóng.', 1;
                END;
            END;

            SET @now = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');

            IF @het_han_luc IS NOT NULL AND @het_han_luc < @now
            BEGIN
                UPDATE dbo.don_dat_ve
                SET trang_thai = 'HET_HAN'
                WHERE id = @don_dat_ve_id;

                UPDATE dbo.ve
                SET trang_thai = 'HET_HAN'
                WHERE don_dat_ve_id = @don_dat_ve_id
                  AND trang_thai    = 'GIU_CHO';

                DELETE gcd
                FROM dbo.giu_cho_doan AS gcd
                JOIN dbo.ve           AS v ON v.id = gcd.ve_id
                WHERE v.don_dat_ve_id = @don_dat_ve_id;

                COMMIT TRANSACTION;

                THROW 50002, N'[ERR_HET_HAN_TTL] Đơn đặt vé đã quá hạn giữ chỗ TTL; hệ thống đã chuyển trạng thái HET_HAN và giải phóng chỗ ngồi.', 1;
            END;

            IF @so_tien <> @tong_tien
            BEGIN
                THROW 50013, N'[ERR_SO_TIEN_KHONG_KHOP] Số tiền thanh toán không khớp với tổng tiền của đơn đặt vé.', 1;
            END;

            -- 5. Ghi dữ liệu thanh toán, phát hành vé & Commit
            INSERT INTO dbo.thanh_toan (
                don_dat_ve_id,
                ca_ban_ve_id,
                phuong_thuc,
                so_tien,
                request_key,
                trang_thai,
                thanh_toan_luc
            )
            VALUES (
                @don_dat_ve_id,
                @ca_ban_ve_id,
                @phuong_thuc,
                @so_tien,
                @request_key,
                'THANH_CONG',
                @now
            );

            SET @thanh_toan_id  = SCOPE_IDENTITY();
            SET @da_xu_ly_truoc = 0;

            UPDATE dbo.don_dat_ve
            SET trang_thai = 'DA_THANH_TOAN'
            WHERE id = @don_dat_ve_id;

            UPDATE dbo.ve
            SET trang_thai = 'DA_XUAT'
            WHERE don_dat_ve_id = @don_dat_ve_id
              AND trang_thai    = 'GIU_CHO';

            UPDATE gcd
            SET gcd.het_han_luc = NULL
            FROM dbo.giu_cho_doan AS gcd
            JOIN dbo.ve           AS v ON v.id = gcd.ve_id
            WHERE v.don_dat_ve_id = @don_dat_ve_id;

            COMMIT TRANSACTION;
        END;
    END TRY
    BEGIN CATCH
        DECLARE @err_num INT = ERROR_NUMBER();

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        IF @err_num IN (2601, 2627)
        BEGIN
            THROW 50004, N'[ERR_TRUNG_REQUEST_KEY] request_key hoặc đơn đặt vé đã bị xung đột thanh toán đồng thời.', 1;
        END;

        THROW;
    END CATCH;

    -- 6. Trả kết quả
    SELECT
        tt.id           AS thanh_toan_id,
        tt.don_dat_ve_id,
        d.ma_don,
        tt.ca_ban_ve_id,
        tt.phuong_thuc,
        tt.so_tien,
        tt.request_key,
        tt.trang_thai   AS trang_thai_thanh_toan,
        d.trang_thai    AS trang_thai_don,
        tt.thanh_toan_luc,
        @da_xu_ly_truoc AS da_xu_ly_truoc_do
    FROM dbo.thanh_toan AS tt
    JOIN dbo.don_dat_ve AS d ON d.id = tt.don_dat_ve_id
    WHERE tt.id = @thanh_toan_id;

    SELECT
        v.id AS ve_id,
        v.ma_ve,
        v.cho_ngoi_id,
        v.ho_ten_hk,
        v.gia_ve,
        v.trang_thai
    FROM dbo.ve AS v
    WHERE v.don_dat_ve_id = @don_dat_ve_id
    ORDER BY v.id ASC;
END;
GO

/* KỊCH BẢN KIỂM THỬ: dbo.sp_xac_nhan_thanh_toan

USE quan_ly_ve_tau_hoa;
GO

-- CA 1: Thanh toán đơn DDV-SE1-005 (963.000đ, VIETQR) còn hạn TTL
DECLARE @d5  BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don        = 'DDV-SE1-005');
DECLARE @kh1 BIGINT = (SELECT id FROM dbo.nguoi_dung WHERE ten_dang_nhap = 'khach_01');

EXEC dbo.sp_xac_nhan_thanh_toan
    @don_dat_ve_id      = @d5,
    @phuong_thuc        = 'VIETQR',
    @so_tien            = 963000,
    @request_key        = 'REQ-TEST-SE1-005',
    @ca_ban_ve_id       = NULL,
    @nguoi_thuc_hien_id = @kh1;

SELECT
    v.ma_ve,
    v.trang_thai,
    COUNT(g.thu_tu_doan)                                   AS so_doan,
    SUM(CASE WHEN g.het_han_luc IS NULL THEN 1 ELSE 0 END) AS so_doan_vinh_vien
FROM dbo.ve           AS v
JOIN dbo.giu_cho_doan AS g ON g.ve_id = v.id
WHERE v.don_dat_ve_id = @d5
GROUP BY v.ma_ve, v.trang_thai;
GO

-- CA 2: Gọi lặp lại cùng request_key cho chính đơn DDV-SE1-005 (idempotent)
DECLARE @d5  BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don        = 'DDV-SE1-005');
DECLARE @kh1 BIGINT = (SELECT id FROM dbo.nguoi_dung WHERE ten_dang_nhap = 'khach_01');

EXEC dbo.sp_xac_nhan_thanh_toan
    @don_dat_ve_id      = @d5,
    @phuong_thuc        = 'VIETQR',
    @so_tien            = 963000,
    @request_key        = 'REQ-TEST-SE1-005',
    @ca_ban_ve_id       = NULL,
    @nguoi_thuc_hien_id = @kh1;
GO

-- CA 3: Lỗi 50004 khi tái sử dụng request_key cho đơn DDV-SE2-006
DECLARE @d6  BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don        = 'DDV-SE2-006');
DECLARE @kh2 BIGINT = (SELECT id FROM dbo.nguoi_dung WHERE ten_dang_nhap = 'khach_02');

EXEC dbo.sp_xac_nhan_thanh_toan
    @don_dat_ve_id      = @d6,
    @phuong_thuc        = 'VIETQR',
    @so_tien            = 1029000,
    @request_key        = 'REQ-TEST-SE1-005',
    @ca_ban_ve_id       = NULL,
    @nguoi_thuc_hien_id = @kh2;
GO

-- CA 4: Lỗi 50002 khi thanh toán đơn quá hạn DDV-SE2-006 và giải phóng ghế
DECLARE @d6  BIGINT = (SELECT id FROM dbo.don_dat_ve WHERE ma_don        = 'DDV-SE2-006');
DECLARE @kh2 BIGINT = (SELECT id FROM dbo.nguoi_dung WHERE ten_dang_nhap = 'khach_02');

EXEC dbo.sp_xac_nhan_thanh_toan
    @don_dat_ve_id      = @d6,
    @phuong_thuc        = 'VIETQR',
    @so_tien            = 1029000,
    @request_key        = 'REQ-TEST-SE2-006',
    @ca_ban_ve_id       = NULL,
    @nguoi_thuc_hien_id = @kh2;
GO

SELECT
    d.ma_don,
    d.trang_thai         AS trang_thai_don,
    v.ma_ve,
    v.cho_ngoi_id,
    v.trang_thai         AS trang_thai_ve,
    COUNT(g.thu_tu_doan) AS so_doan_con_lai
FROM dbo.don_dat_ve        AS d
JOIN dbo.ve                AS v ON v.don_dat_ve_id = d.id
LEFT JOIN dbo.giu_cho_doan AS g ON g.ve_id         = v.id
WHERE d.ma_don = 'DDV-SE2-006'
GROUP BY d.ma_don, d.trang_thai, v.ma_ve, v.cho_ngoi_id, v.trang_thai
ORDER BY v.ma_ve;
GO

*/
