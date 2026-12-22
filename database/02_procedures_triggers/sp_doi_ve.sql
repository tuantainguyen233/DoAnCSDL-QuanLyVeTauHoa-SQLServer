-- Stored Procedure: dbo.sp_doi_ve
-- Mô tả: Đổi chuyến, chỗ ngồi hoặc chặng cho vé đã xuất, tính phí chênh lệch và cập nhật khóa đoạn.

USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_doi_ve
    @ve_cu_id           BIGINT,
    @chuyen_tau_moi_id  BIGINT,
    @cho_ngoi_moi_id    BIGINT,
    @ga_di_moi_id       BIGINT,
    @ga_den_moi_id      BIGINT,
    @ly_do              NVARCHAR(255) = NULL,
    @nhan_vien_duyet_id BIGINT        = NULL,
    @ca_ban_ve_id       BIGINT        = NULL,
    @nguoi_thuc_hien_id BIGINT        = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @don_dat_ve_id         BIGINT,
        @ma_ve_cu              VARCHAR(30),
        @chuyen_tau_cu_id      BIGINT,
        @cho_ngoi_cu_id        BIGINT,
        @ga_di_cu_id           BIGINT,
        @ga_den_cu_id          BIGINT,
        @thu_tu_ga_di_cu       INT,
        @doi_tuong_id          BIGINT,
        @ho_ten_hk             NVARCHAR(100),
        @loai_giay_to          VARCHAR(30),
        @so_giay_to            VARCHAR(30),
        @ngay_sinh_hk          DATE,
        @gia_ve_cu             DECIMAL(18,0),
        @trang_thai_ve_cu      VARCHAR(20),
        @ma_doi_tuong          VARCHAR(30),
        @ty_le_giam            DECIMAL(5,2),
        @chiem_cho             BIT,
        @so_tre_em_duoi_6      INT = 0,
        @so_nguoi_di_kem       INT = 0;

    DECLARE
        @nv_duyet_id           BIGINT,
        @session_user_id       BIGINT,
        @mac_tau_moi           VARCHAR(20),
        @tuyen_moi_id          BIGINT,
        @ngay_khoi_hanh_moi    DATE,
        @trang_thai_chuyen_moi VARCHAR(20),
        @thu_tu_ga_di_moi      INT,
        @km_di_moi             INT,
        @gio_di_moi            DATETIMEOFFSET(0),
        @thu_tu_ga_den_moi     INT,
        @km_den_moi            INT,
        @toa_xe_moi_id         BIGINT,
        @hang_cho_moi_id       BIGINT,
        @he_so_tang_moi        DECIMAL(4,2),
        @trang_thai_cho_moi    VARCHAR(20),
        @trang_thai_toa_moi    VARCHAR(20);

    DECLARE
        @now                   DATETIMEOFFSET(0),
        @gio_di_cu             DATETIMEOFFSET(0),
        @so_phut_con_lai       DECIMAL(18,4),
        @phien_ban_gia_moi_id  BIGINT,
        @don_gia_km_moi        DECIMAL(12,0),
        @so_km_moi             INT,
        @gia_goc_moi           DECIMAL(18,0),
        @so_tien_giam_moi      DECIMAL(18,0),
        @gia_ve_moi            DECIMAL(18,0),
        @ty_le_phi             DECIMAL(5,2),
        @phi_phat              DECIMAL(18,0),
        @tien_chenh_lech       DECIMAL(18,0),
        @ma_ve_moi             VARCHAR(30),
        @ve_moi_id             BIGINT,
        @yeu_cau_id            BIGINT;

    DECLARE @expired_dons TABLE (don_dat_ve_id BIGINT NOT NULL PRIMARY KEY);

    -- 1. Kiểm tra đầu vào
    SET @ly_do           = NULLIF(LTRIM(RTRIM(@ly_do)), N'');
    SET @nv_duyet_id     = COALESCE(@nhan_vien_duyet_id, @nguoi_thuc_hien_id);
    SET @session_user_id = COALESCE(@nguoi_thuc_hien_id, @nhan_vien_duyet_id);

    IF @ve_cu_id IS NULL OR @chuyen_tau_moi_id IS NULL OR @cho_ngoi_moi_id IS NULL
       OR @ga_di_moi_id IS NULL OR @ga_den_moi_id IS NULL
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Phải cung cấp đầy đủ @ve_cu_id, @chuyen_tau_moi_id, @cho_ngoi_moi_id, @ga_di_moi_id và @ga_den_moi_id.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 2. Gán ngữ cảnh Audit & khóa đơn, vé cũ
        EXEC sys.sp_set_session_context
            @key       = N'nguoi_thuc_hien_id',
            @value     = @session_user_id,
            @read_only = 0;

        SELECT @don_dat_ve_id = don_dat_ve_id
        FROM dbo.ve
        WHERE id = @ve_cu_id;

        IF @don_dat_ve_id IS NULL
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy vé cũ theo @ve_cu_id đã cung cấp.', 1;

        SELECT @don_dat_ve_id = id
        FROM dbo.don_dat_ve WITH (UPDLOCK, ROWLOCK)
        WHERE id = @don_dat_ve_id;

        SELECT
            @ma_ve_cu         = v.ma_ve,
            @chuyen_tau_cu_id = v.chuyen_tau_id,
            @cho_ngoi_cu_id   = v.cho_ngoi_id,
            @ga_di_cu_id      = v.ga_di_id,
            @ga_den_cu_id     = v.ga_den_id,
            @thu_tu_ga_di_cu  = v.thu_tu_ga_di,
            @doi_tuong_id     = v.doi_tuong_id,
            @ho_ten_hk        = v.ho_ten_hk,
            @loai_giay_to     = v.loai_giay_to,
            @so_giay_to       = v.so_giay_to,
            @ngay_sinh_hk     = v.ngay_sinh_hk,
            @gia_ve_cu        = v.gia_ve,
            @trang_thai_ve_cu = v.trang_thai
        FROM dbo.ve AS v WITH (UPDLOCK, ROWLOCK)
        WHERE v.id = @ve_cu_id;

        -- 3. Kiểm tra điều kiện đổi vé, ca bán vé & quy tắc BR09
        IF @trang_thai_ve_cu = 'DA_SOAT'
            THROW 50005, N'[ERR_VE_DA_SOAT] Vé đã được soát lên tàu, không thể thực hiện đổi vé.', 1;

        IF @trang_thai_ve_cu <> 'DA_XUAT'
            THROW 50009, N'[ERR_TRANG_THAI_KHONG_HOP_LE] Chỉ cho phép đổi vé đang ở trạng thái DA_XUAT.', 1;

        SELECT @ma_doi_tuong = ma_doi_tuong, @ty_le_giam = ty_le_giam, @chiem_cho = chiem_cho
        FROM dbo.doi_tuong_khach
        WHERE id = @doi_tuong_id;

        IF @cho_ngoi_cu_id IS NULL OR @chiem_cho = 0 OR @ma_doi_tuong = 'TRE_EM_DUOI_6'
            THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Không cho phép đổi ghế trực tiếp vé trẻ em dưới 6 tuổi (không chiếm chỗ).', 1;

        IF @chuyen_tau_moi_id = @chuyen_tau_cu_id AND @cho_ngoi_moi_id = @cho_ngoi_cu_id
           AND @ga_di_moi_id = @ga_di_cu_id AND @ga_den_moi_id = @ga_den_cu_id
            THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Thông tin chuyến tàu, chỗ ngồi và chặng mới trùng hoàn toàn với vé cũ.', 1;

        IF @ca_ban_ve_id IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM dbo.ca_ban_ve WHERE id = @ca_ban_ve_id AND trang_thai = 'DANG_MO')
            THROW 50021, N'[ERR_CA_KHONG_HOP_LE] Ca bán vé không tồn tại hoặc đã đóng (không ở trạng thái DANG_MO).', 1;

        IF @nv_duyet_id IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM dbo.nguoi_dung WHERE id = @nv_duyet_id)
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy tài khoản nhân viên duyệt đổi vé.', 1;

        IF @chuyen_tau_moi_id <> @chuyen_tau_cu_id
        BEGIN
            SELECT
                @so_tre_em_duoi_6 = ISNULL(SUM(CASE WHEN dt.ma_doi_tuong = 'TRE_EM_DUOI_6' THEN 1 ELSE 0 END), 0),
                @so_nguoi_di_kem  = ISNULL(SUM(CASE WHEN dt.ma_doi_tuong NOT IN ('TRE_EM_6_10', 'TRE_EM_DUOI_6') THEN 1 ELSE 0 END), 0)
            FROM dbo.ve              AS v
            JOIN dbo.doi_tuong_khach AS dt ON dt.id = v.doi_tuong_id
            WHERE v.don_dat_ve_id = @don_dat_ve_id
              AND v.chuyen_tau_id = @chuyen_tau_cu_id
              AND v.id            <> @ve_cu_id
              AND v.trang_thai IN ('GIU_CHO', 'DA_XUAT', 'DA_SOAT');

            IF @so_tre_em_duoi_6 > @so_nguoi_di_kem
                THROW 50006, N'[ERR_VI_PHAM_TRE_EM_BR09] Không thể đổi vé người đi kèm sang chuyến khác khi trên chuyến cũ vẫn còn vé trẻ em dưới 6 tuổi vượt quá số người đi kèm.', 1;
        END;

        -- 4. Kiểm tra chuyến tàu mới, lịch trình & mốc phạt 24h / 4h
        SELECT
            @mac_tau_moi           = mac_tau,
            @tuyen_moi_id          = tuyen_id,
            @ngay_khoi_hanh_moi    = ngay_khoi_hanh,
            @trang_thai_chuyen_moi = trang_thai
        FROM dbo.chuyen_tau
        WHERE id = @chuyen_tau_moi_id;

        IF @tuyen_moi_id IS NULL
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy chuyến tàu mới theo @chuyen_tau_moi_id.', 1;

        IF @trang_thai_chuyen_moi <> 'MO_BAN'
            THROW 50009, N'[ERR_TRANG_THAI_KHONG_HOP_LE] Chỉ cho phép đổi sang chuyến tàu đang ở trạng thái MO_BAN.', 1;

        SELECT @thu_tu_ga_di_moi = thu_tu_dung, @km_di_moi = km_tich_luy, @gio_di_moi = gio_di
        FROM dbo.lich_trinh_ga
        WHERE chuyen_tau_id = @chuyen_tau_moi_id AND ga_id = @ga_di_moi_id;

        SELECT @thu_tu_ga_den_moi = thu_tu_dung, @km_den_moi = km_tich_luy
        FROM dbo.lich_trinh_ga
        WHERE chuyen_tau_id = @chuyen_tau_moi_id AND ga_id = @ga_den_moi_id;

        IF @thu_tu_ga_di_moi IS NULL OR @thu_tu_ga_den_moi IS NULL OR @thu_tu_ga_di_moi >= @thu_tu_ga_den_moi
            THROW 50010, N'[ERR_CHANG_KHONG_HOP_LE] Cặp ga đi/đến mới không thuộc lịch trình chuyến tàu mới hoặc sai thứ tự chặng.', 1;

        SET @now = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');

        IF @gio_di_moi IS NULL OR @gio_di_moi <= @now
            THROW 50009, N'[ERR_TRANG_THAI_KHONG_HOP_LE] Chuyến tàu mới đã quá giờ khởi hành tại ga đi mới.', 1;

        SELECT @gio_di_cu = gio_di
        FROM dbo.lich_trinh_ga
        WHERE chuyen_tau_id = @chuyen_tau_cu_id AND thu_tu_dung = @thu_tu_ga_di_cu;

        IF @gio_di_cu IS NULL
            THROW 50003, N'[ERR_QUA_HAN_HOAN_4H] Không xác định được giờ tàu khởi hành tại ga đi của vé cũ.', 1;

        SET @so_phut_con_lai = DATEDIFF(SECOND, @now, @gio_di_cu) / 60.0;

        IF @so_phut_con_lai < 240.0
            THROW 50003, N'[ERR_QUA_HAN_HOAN_4H] Đã quá hạn đổi vé: chỉ cho phép đổi trước giờ tàu chạy tại ga đi của vé cũ ít nhất 4 giờ.', 1;

        SET @ty_le_phi = CASE WHEN @so_phut_con_lai < 1440.0 THEN 20.00 ELSE 10.00 END;

        -- 5. Khóa chỗ ngồi, kiểm tra chỗ mới & dọn giữ chỗ hết hạn
        IF (SELECT COUNT(*) FROM dbo.cho_ngoi WITH (UPDLOCK, ROWLOCK) WHERE id IN (@cho_ngoi_cu_id, @cho_ngoi_moi_id)) = 0
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy chỗ ngồi.', 1;

        SELECT
            @toa_xe_moi_id      = tx.id,
            @hang_cho_moi_id    = tx.hang_cho_id,
            @he_so_tang_moi     = cn.he_so_tang,
            @trang_thai_cho_moi = cn.trang_thai,
            @trang_thai_toa_moi = tx.trang_thai
        FROM dbo.cho_ngoi          AS cn
        JOIN dbo.toa_xe            AS tx   ON tx.id              = cn.toa_xe_id
        JOIN dbo.chuyen_tau_toa_xe AS cttx ON cttx.toa_xe_id     = tx.id
                                          AND cttx.chuyen_tau_id = @chuyen_tau_moi_id
        WHERE cn.id = @cho_ngoi_moi_id;

        IF @toa_xe_moi_id IS NULL
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy chỗ ngồi mới hoặc chỗ ngồi không thuộc toa ghép vào chuyến tàu mới.', 1;

        IF @trang_thai_toa_moi <> 'HOAT_DONG' OR @trang_thai_cho_moi <> 'HOAT_DONG'
            THROW 50007, N'[ERR_GHE_BAO_TRI] Chỗ ngồi hoặc toa xe mới đang ở trạng thái bảo trì (BAO_TRI), không thể đổi sang.', 1;

        INSERT INTO @expired_dons (don_dat_ve_id)
        SELECT DISTINCT v.don_dat_ve_id
        FROM dbo.giu_cho_doan AS gcd
        JOIN dbo.ve           AS v ON v.id = gcd.ve_id
        JOIN dbo.don_dat_ve   AS d ON d.id = v.don_dat_ve_id
        WHERE gcd.chuyen_tau_id = @chuyen_tau_moi_id
          AND gcd.cho_ngoi_id   = @cho_ngoi_moi_id
          AND gcd.thu_tu_doan BETWEEN @thu_tu_ga_di_moi AND (@thu_tu_ga_den_moi - 1)
          AND gcd.het_han_luc IS NOT NULL
          AND gcd.het_han_luc <= @now
          AND d.trang_thai    = 'GIU_CHO'
          AND d.het_han_luc   <= @now;

        IF EXISTS (SELECT 1 FROM @expired_dons)
        BEGIN
            UPDATE dbo.don_dat_ve
            SET trang_thai = 'HET_HAN'
            WHERE id IN (SELECT don_dat_ve_id FROM @expired_dons)
              AND trang_thai = 'GIU_CHO';

            UPDATE dbo.ve
            SET trang_thai = 'HET_HAN'
            WHERE don_dat_ve_id IN (SELECT don_dat_ve_id FROM @expired_dons)
              AND trang_thai = 'GIU_CHO';

            DELETE gcd
            FROM dbo.giu_cho_doan AS gcd
            JOIN dbo.ve           AS v ON v.id = gcd.ve_id
            WHERE v.don_dat_ve_id IN (SELECT don_dat_ve_id FROM @expired_dons)
              AND v.trang_thai = 'HET_HAN';
        END;

        IF EXISTS (
            SELECT 1
            FROM dbo.giu_cho_doan
            WHERE chuyen_tau_id = @chuyen_tau_moi_id
              AND cho_ngoi_id   = @cho_ngoi_moi_id
              AND thu_tu_doan BETWEEN @thu_tu_ga_di_moi AND (@thu_tu_ga_den_moi - 1)
              AND ve_id <> @ve_cu_id
        )
            THROW 50001, N'[ERR_GHE_DA_GIU] Chỗ ngồi mới đã có người giữ hoặc mua trên ít nhất một đoạn giao nhau.', 1;

        -- 6. Tra bảng giá mới & tính phí phạt, tiền chênh lệch
        SELECT TOP (1)
            @phien_ban_gia_moi_id = pbg.id,
            @don_gia_km_moi       = pbg.don_gia_km
        FROM dbo.phien_ban_gia AS pbg
        WHERE pbg.tuyen_id    = @tuyen_moi_id
          AND pbg.hang_cho_id = @hang_cho_moi_id
          AND pbg.trang_thai  = 'HOAT_DONG'
          AND @ngay_khoi_hanh_moi >= pbg.tu_ngay
          AND (pbg.den_ngay IS NULL OR @ngay_khoi_hanh_moi < pbg.den_ngay)
        ORDER BY pbg.tu_ngay DESC, pbg.id DESC;

        IF @phien_ban_gia_moi_id IS NULL
            THROW 50011, N'[ERR_KHONG_CO_BANG_GIA] Không tìm thấy phiên bản giá hiệu lực cho tuyến tàu và hạng chỗ mới.', 1;

        SET @so_km_moi        = @km_den_moi - @km_di_moi;
        SET @gia_goc_moi      = CAST(ROUND(@so_km_moi * @don_gia_km_moi * @he_so_tang_moi, 0) AS DECIMAL(18,0));
        SET @gia_ve_moi       = CAST(ROUND(@gia_goc_moi * (1.0 - @ty_le_giam / 100.0), -3) AS DECIMAL(18,0));
        SET @so_tien_giam_moi = CASE WHEN @ty_le_giam = 0 OR @gia_goc_moi <= @gia_ve_moi THEN 0 ELSE @gia_goc_moi - @gia_ve_moi END;
        SET @phi_phat         = CAST(ROUND(@gia_ve_cu * @ty_le_phi / 100.0, -3) AS DECIMAL(18,0));
        SET @tien_chenh_lech  = (@gia_ve_moi + @phi_phat) - @gia_ve_cu;

        -- 7. Cập nhật vé cũ, phát hành vé mới, khóa đoạn mới, ghi yêu cầu & Commit
        UPDATE dbo.ve SET trang_thai = 'DA_DOI' WHERE id = @ve_cu_id;
        DELETE FROM dbo.giu_cho_doan WHERE ve_id = @ve_cu_id;

        SET @ma_ve_moi = LEFT('VE-' + @mac_tau_moi + '-' + LEFT(REPLACE(CAST(NEWID() AS VARCHAR(36)), '-', ''), 12), 30);

        INSERT INTO dbo.ve (
            ma_ve, don_dat_ve_id, chuyen_tau_id, cho_ngoi_id,
            ga_di_id, ga_den_id, thu_tu_ga_di, thu_tu_ga_den,
            phien_ban_gia_id, doi_tuong_id, ho_ten_hk, loai_giay_to, so_giay_to, ngay_sinh_hk,
            gia_goc, so_tien_giam, gia_ve, trang_thai, soat_ve_luc
        )
        VALUES (
            @ma_ve_moi, @don_dat_ve_id, @chuyen_tau_moi_id, @cho_ngoi_moi_id,
            @ga_di_moi_id, @ga_den_moi_id, @thu_tu_ga_di_moi, @thu_tu_ga_den_moi,
            @phien_ban_gia_moi_id, @doi_tuong_id, @ho_ten_hk, @loai_giay_to, @so_giay_to, @ngay_sinh_hk,
            @gia_goc_moi, @so_tien_giam_moi, @gia_ve_moi, 'DA_XUAT', NULL
        );

        SET @ve_moi_id = SCOPE_IDENTITY();

        INSERT INTO dbo.giu_cho_doan (chuyen_tau_id, cho_ngoi_id, thu_tu_doan, ve_id, het_han_luc)
        SELECT @chuyen_tau_moi_id, @cho_ngoi_moi_id, gs.value, @ve_moi_id, NULL
        FROM GENERATE_SERIES(@thu_tu_ga_di_moi, @thu_tu_ga_den_moi - 1) AS gs;

        INSERT INTO dbo.yeu_cau_hoan_doi (
            ve_cu_id, ve_moi_id, nhan_vien_duyet_id, ca_ban_ve_id,
            loai_yeu_cau, trang_thai, ty_le_phi, phi_phat, tien_hoan_tra, tien_chenh_lech, ly_do, thuc_hien_luc
        )
        VALUES (
            @ve_cu_id, @ve_moi_id, @nv_duyet_id, @ca_ban_ve_id,
            'DOI_VE', 'DA_DUYET', @ty_le_phi, @phi_phat, 0, @tien_chenh_lech, @ly_do, @now
        );

        SET @yeu_cau_id = SCOPE_IDENTITY();

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        DECLARE @err_num INT = ERROR_NUMBER();

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        IF @err_num IN (2601, 2627)
            THROW 50001, N'[ERR_GHE_DA_GIU] Chỗ ngồi mới đã bị giữ hoặc bán đồng thời trên ít nhất một đoạn giao nhau.', 1;

        THROW;
    END CATCH;

    -- 8. Trả kết quả đổi vé
    SELECT
        yc.id           AS yeu_cau_id,
        yc.ve_cu_id,
        v_cu.ma_ve      AS ma_ve_cu,
        yc.ve_moi_id,
        v_moi.ma_ve     AS ma_ve_moi,
        yc.loai_yeu_cau,
        v_cu.gia_ve     AS gia_ve_cu,
        v_moi.gia_ve    AS gia_ve_moi,
        yc.ty_le_phi,
        yc.phi_phat,
        yc.tien_hoan_tra,
        yc.tien_chenh_lech,
        yc.thuc_hien_luc
    FROM dbo.yeu_cau_hoan_doi AS yc
    JOIN dbo.ve               AS v_cu  ON v_cu.id  = yc.ve_cu_id
    JOIN dbo.ve               AS v_moi ON v_moi.id = yc.ve_moi_id
    WHERE yc.id = @yeu_cau_id;
END;
GO
