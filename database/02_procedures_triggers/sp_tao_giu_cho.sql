-- Stored Procedure: dbo.sp_tao_giu_cho
-- Mô tả: Tạo đơn đặt vé giữ chỗ đa chặng có TTL, khóa chỗ chống deadlock và chụp giá vé.

USE quan_ly_ve_tau_hoa;
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO

CREATE OR ALTER PROCEDURE dbo.sp_tao_giu_cho
    @chuyen_tau_id      BIGINT,
    @ga_di_id           BIGINT,
    @ga_den_id          BIGINT,
    @kenh_ban           VARCHAR(20),
    @nguoi_dat_id       BIGINT        = NULL,
    @ca_ban_ve_id       BIGINT        = NULL,
    @ho_ten_nguoi_dat   NVARCHAR(100),
    @sdt_lien_he        VARCHAR(15),
    @email              NVARCHAR(150) = NULL,
    @hanh_khach_json    NVARCHAR(MAX),
    @ttl_phut           INT           = 10,
    @nguoi_thuc_hien_id BIGINT        = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE
        @now             DATETIMEOFFSET(0),
        @het_han         DATETIMEOFFSET(0),
        @mac_tau         VARCHAR(20),
        @tuyen_id        BIGINT,
        @ngay_khoi_hanh  DATE,
        @trang_thai_ct   VARCHAR(20),
        @thu_tu_ga_di    INT,
        @thu_tu_ga_den   INT,
        @km_di           INT,
        @km_den          INT,
        @so_km           INT,
        @gio_di_ga_di    DATETIMEOFFSET(0),
        @so_tre_duoi_6   INT,
        @so_nguoi_di_kem INT,
        @pbg_fallback_id BIGINT,
        @tong_tien       DECIMAL(18,0),
        @don_dat_ve_id   BIGINT,
        @ma_don          VARCHAR(30);

    DECLARE @ds_hk TABLE (
        stt              INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        cho_ngoi_id      BIGINT            NULL,
        doi_tuong_id     BIGINT            NULL,
        ma_doi_tuong     VARCHAR(30)       NULL,
        ty_le_giam       DECIMAL(5,2)      NULL,
        chiem_cho        BIT               NULL,
        ho_ten_hk        NVARCHAR(100)     NULL,
        loai_giay_to     VARCHAR(30)       NULL,
        so_giay_to       VARCHAR(30)       NULL,
        ngay_sinh_hk     DATE              NULL,
        hang_cho_id      BIGINT            NULL,
        he_so_tang       DECIMAL(4,2)      NULL,
        dang_bao_tri     BIT               NOT NULL DEFAULT 0,
        phien_ban_gia_id BIGINT            NULL,
        don_gia_km       DECIMAL(12,0)     NULL,
        gia_goc          DECIMAL(18,0)     NOT NULL DEFAULT 0,
        so_tien_giam     DECIMAL(18,0)     NOT NULL DEFAULT 0,
        gia_ve           DECIMAL(18,0)     NOT NULL DEFAULT 0
    );

    DECLARE @don_het_han TABLE (don_dat_ve_id BIGINT NOT NULL PRIMARY KEY);

    -- 1. Kiểm tra đầu vào & đọc danh sách hành khách từ JSON
    SET @kenh_ban         = NULLIF(LTRIM(RTRIM(@kenh_ban)), '');
    SET @ho_ten_nguoi_dat = NULLIF(LTRIM(RTRIM(@ho_ten_nguoi_dat)), N'');
    SET @sdt_lien_he      = NULLIF(LTRIM(RTRIM(@sdt_lien_he)), '');
    SET @email            = NULLIF(LTRIM(RTRIM(@email)), N'');

    IF @chuyen_tau_id IS NULL OR @ga_di_id IS NULL OR @ga_den_id IS NULL
       OR @ho_ten_nguoi_dat IS NULL
       OR @sdt_lien_he IS NULL OR @sdt_lien_he NOT LIKE '0[0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
       OR @kenh_ban IS NULL OR @kenh_ban NOT IN ('ONLINE', 'TAI_QUAY')
       OR @ttl_phut IS NULL OR @ttl_phut NOT BETWEEN 1 AND 60
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Tham số đặt vé không hợp lệ (kiểm tra chuyến, ga, họ tên, SĐT 10 số, kênh bán, TTL).', 1;

    IF @kenh_ban = 'TAI_QUAY' AND @ca_ban_ve_id IS NULL
        THROW 50021, N'[ERR_CA_KHONG_HOP_LE] Đơn đặt vé kênh TAI_QUAY bắt buộc phải truyền @ca_ban_ve_id đang mở.', 1;

    IF @hanh_khach_json IS NULL OR ISJSON(@hanh_khach_json) <> 1 OR LEFT(LTRIM(@hanh_khach_json), 1) <> N'['
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] @hanh_khach_json phải là một mảng JSON hợp lệ.', 1;

    INSERT INTO @ds_hk (
        cho_ngoi_id, doi_tuong_id, ma_doi_tuong, ty_le_giam, chiem_cho,
        ho_ten_hk, loai_giay_to, so_giay_to, ngay_sinh_hk
    )
    SELECT
        j.cho_ngoi_id,
        dt.id,
        dt.ma_doi_tuong,
        dt.ty_le_giam,
        dt.chiem_cho,
        NULLIF(LTRIM(RTRIM(j.ho_ten_hk)), N''),
        NULLIF(LTRIM(RTRIM(j.loai_giay_to)), ''),
        NULLIF(LTRIM(RTRIM(j.so_giay_to)), ''),
        j.ngay_sinh_hk
    FROM OPENJSON(@hanh_khach_json)
    WITH (
        cho_ngoi_id  BIGINT        '$.cho_ngoi_id',
        doi_tuong_id BIGINT        '$.doi_tuong_id',
        ma_doi_tuong VARCHAR(30)   '$.ma_doi_tuong',
        ho_ten_hk    NVARCHAR(100) '$.ho_ten_hk',
        loai_giay_to VARCHAR(30)   '$.loai_giay_to',
        so_giay_to   VARCHAR(30)   '$.so_giay_to',
        ngay_sinh_hk DATE          '$.ngay_sinh_hk'
    ) AS j
    LEFT JOIN dbo.doi_tuong_khach AS dt
           ON (j.doi_tuong_id IS NOT NULL AND dt.id = j.doi_tuong_id)
           OR (j.doi_tuong_id IS NULL AND dt.ma_doi_tuong = NULLIF(LTRIM(RTRIM(j.ma_doi_tuong)), ''));

    IF NOT EXISTS (SELECT 1 FROM @ds_hk)
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Danh sách hành khách @hanh_khach_json phải có ít nhất 1 phần tử.', 1;

    IF EXISTS (
        SELECT 1 FROM @ds_hk
        WHERE doi_tuong_id IS NULL
           OR ho_ten_hk IS NULL
           OR loai_giay_to IS NULL
           OR loai_giay_to NOT IN ('CCCD', 'HO_CHIEU', 'GIAY_KHAI_SINH', 'THE_SV')
    )
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Thông tin hành khách, loại giấy tờ hoặc đối tượng khách không hợp lệ.', 1;

    IF EXISTS (
        SELECT 1 FROM @ds_hk
        WHERE (chiem_cho = 0 AND cho_ngoi_id IS NOT NULL)
           OR (chiem_cho = 1 AND cho_ngoi_id IS NULL)
    )
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Trẻ em dưới 6 tuổi bắt buộc cho_ngoi_id = NULL; hành khách chiếm chỗ bắt buộc có cho_ngoi_id.', 1;

    IF EXISTS (
        SELECT cho_ngoi_id FROM @ds_hk
        WHERE cho_ngoi_id IS NOT NULL
        GROUP BY cho_ngoi_id
        HAVING COUNT(*) > 1
    )
        THROW 50012, N'[ERR_DU_LIEU_DAU_VAO] Không được đặt trùng cùng một cho_ngoi_id trong cùng một đơn.', 1;

    SELECT
        @so_tre_duoi_6   = SUM(CASE WHEN ma_doi_tuong = 'TRE_EM_DUOI_6' THEN 1 ELSE 0 END),
        @so_nguoi_di_kem = SUM(CASE WHEN ma_doi_tuong NOT IN ('TRE_EM_6_10', 'TRE_EM_DUOI_6') THEN 1 ELSE 0 END)
    FROM @ds_hk;

    IF ISNULL(@so_tre_duoi_6, 0) > ISNULL(@so_nguoi_di_kem, 0)
        THROW 50006, N'[ERR_VI_PHAM_TRE_EM_BR09] Số lượng trẻ em dưới 6 tuổi vượt quá số người đi kèm hợp lệ trong cùng đơn.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 2. Gán ngữ cảnh Audit & kiểm tra chuyến tàu, ca bán vé, lịch trình
        EXEC sys.sp_set_session_context
            @key       = N'nguoi_thuc_hien_id',
            @value     = @nguoi_thuc_hien_id,
            @read_only = 0;

        SET @now     = SWITCHOFFSET(SYSDATETIMEOFFSET(), '+07:00');
        SET @het_han = DATEADD(MINUTE, @ttl_phut, @now);

        IF @nguoi_dat_id IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM dbo.nguoi_dung WHERE id = @nguoi_dat_id)
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy tài khoản người đặt theo @nguoi_dat_id.', 1;

        SELECT
            @mac_tau        = ct.mac_tau,
            @tuyen_id       = ct.tuyen_id,
            @ngay_khoi_hanh = ct.ngay_khoi_hanh,
            @trang_thai_ct  = ct.trang_thai
        FROM dbo.chuyen_tau AS ct
        WHERE ct.id = @chuyen_tau_id;

        IF @tuyen_id IS NULL
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Không tìm thấy chuyến tàu theo @chuyen_tau_id.', 1;

        IF @trang_thai_ct <> 'MO_BAN'
            THROW 50009, N'[ERR_TRANG_THAI_KHONG_HOP_LE] Chuyến tàu hiện không ở trạng thái MO_BAN để đặt giữ chỗ.', 1;

        IF (@kenh_ban = 'TAI_QUAY' OR @ca_ban_ve_id IS NOT NULL)
           AND NOT EXISTS (SELECT 1 FROM dbo.ca_ban_ve WHERE id = @ca_ban_ve_id AND trang_thai = 'DANG_MO')
            THROW 50021, N'[ERR_CA_KHONG_HOP_LE] Ca bán vé không hợp lệ hoặc đã đóng.', 1;

        SELECT @thu_tu_ga_di = thu_tu_dung, @km_di = km_tich_luy, @gio_di_ga_di = gio_di
        FROM dbo.lich_trinh_ga
        WHERE chuyen_tau_id = @chuyen_tau_id AND ga_id = @ga_di_id;

        SELECT @thu_tu_ga_den = thu_tu_dung, @km_den = km_tich_luy
        FROM dbo.lich_trinh_ga
        WHERE chuyen_tau_id = @chuyen_tau_id AND ga_id = @ga_den_id;

        IF @thu_tu_ga_di IS NULL OR @thu_tu_ga_den IS NULL OR @thu_tu_ga_di >= @thu_tu_ga_den
            THROW 50010, N'[ERR_CHANG_KHONG_HOP_LE] Cặp ga đi/đến không thuộc lịch trình chuyến hoặc sai thứ tự chặng.', 1;

        IF @gio_di_ga_di IS NULL OR @gio_di_ga_di <= @now
            THROW 50009, N'[ERR_TRANG_THAI_KHONG_HOP_LE] Chuyến tàu đã khởi hành qua ga đi, không thể đặt giữ chỗ.', 1;

        SET @so_km = @km_den - @km_di;

        -- 3. Khóa chỗ ngồi, kiểm tra bảo trì & dọn đơn giữ chỗ hết hạn
        UPDATE hk
        SET hk.hang_cho_id  = tx.hang_cho_id,
            hk.he_so_tang   = cn.he_so_tang,
            hk.dang_bao_tri = CASE WHEN tx.trang_thai <> 'HOAT_DONG' OR cn.trang_thai <> 'HOAT_DONG' THEN 1 ELSE 0 END
        FROM @ds_hk                AS hk
        JOIN dbo.cho_ngoi          AS cn   WITH (UPDLOCK, ROWLOCK) ON cn.id              = hk.cho_ngoi_id
        JOIN dbo.toa_xe            AS tx   ON tx.id              = cn.toa_xe_id
        JOIN dbo.chuyen_tau_toa_xe AS cttx ON cttx.chuyen_tau_id = @chuyen_tau_id
                                          AND cttx.toa_xe_id     = tx.id
        WHERE hk.cho_ngoi_id IS NOT NULL;

        IF EXISTS (SELECT 1 FROM @ds_hk WHERE cho_ngoi_id IS NOT NULL AND hang_cho_id IS NULL)
            THROW 50008, N'[ERR_KHONG_TIM_THAY] Chỗ ngồi không tồn tại hoặc không thuộc toa xe được ghép cho chuyến tàu này.', 1;

        IF EXISTS (SELECT 1 FROM @ds_hk WHERE dang_bao_tri = 1)
            THROW 50007, N'[ERR_GHE_BAO_TRI] Chỗ ngồi hoặc toa xe đang ở trạng thái bảo trì (BAO_TRI), không thể đặt giữ chỗ.', 1;

        INSERT INTO @don_het_han (don_dat_ve_id)
        SELECT DISTINCT v.don_dat_ve_id
        FROM dbo.giu_cho_doan AS gcd
        JOIN dbo.ve           AS v  ON v.id           = gcd.ve_id
        JOIN dbo.don_dat_ve   AS d  ON d.id           = v.don_dat_ve_id
        JOIN @ds_hk           AS hk ON hk.cho_ngoi_id = gcd.cho_ngoi_id
        WHERE gcd.chuyen_tau_id = @chuyen_tau_id
          AND gcd.thu_tu_doan BETWEEN @thu_tu_ga_di AND (@thu_tu_ga_den - 1)
          AND gcd.het_han_luc IS NOT NULL
          AND gcd.het_han_luc <= @now
          AND d.trang_thai    = 'GIU_CHO'
          AND d.het_han_luc   <= @now;

        IF EXISTS (SELECT 1 FROM @don_het_han)
        BEGIN
            UPDATE dbo.don_dat_ve
            SET trang_thai = 'HET_HAN'
            WHERE id IN (SELECT don_dat_ve_id FROM @don_het_han)
              AND trang_thai = 'GIU_CHO';

            UPDATE dbo.ve
            SET trang_thai = 'HET_HAN'
            WHERE don_dat_ve_id IN (SELECT don_dat_ve_id FROM @don_het_han)
              AND trang_thai = 'GIU_CHO';

            DELETE gcd
            FROM dbo.giu_cho_doan AS gcd
            JOIN dbo.ve           AS v ON v.id = gcd.ve_id
            WHERE v.don_dat_ve_id IN (SELECT don_dat_ve_id FROM @don_het_han)
              AND v.trang_thai = 'HET_HAN';
        END;

        IF EXISTS (
            SELECT 1
            FROM dbo.giu_cho_doan AS gcd
            JOIN @ds_hk           AS hk ON hk.cho_ngoi_id = gcd.cho_ngoi_id
            WHERE gcd.chuyen_tau_id = @chuyen_tau_id
              AND gcd.thu_tu_doan BETWEEN @thu_tu_ga_di AND (@thu_tu_ga_den - 1)
        )
            THROW 50001, N'[ERR_GHE_DA_GIU] Chỗ ngồi đã được giữ hoặc đã bán trên ít nhất một đoạn giao nhau của chặng.', 1;

        -- 4. Tra bảng giá hiệu lực mới nhất & tính giá vé (BR08)
        UPDATE hk
        SET hk.phien_ban_gia_id = pbg.id,
            hk.don_gia_km       = pbg.don_gia_km
        FROM @ds_hk AS hk
        OUTER APPLY (
            SELECT TOP (1) p.id, p.don_gia_km
            FROM dbo.phien_ban_gia AS p
            WHERE p.tuyen_id    = @tuyen_id
              AND p.hang_cho_id = hk.hang_cho_id
              AND p.trang_thai  = 'HOAT_DONG'
              AND @ngay_khoi_hanh >= p.tu_ngay
              AND (p.den_ngay IS NULL OR @ngay_khoi_hanh < p.den_ngay)
            ORDER BY p.tu_ngay DESC, p.id DESC
        ) AS pbg
        WHERE hk.cho_ngoi_id IS NOT NULL;

        IF EXISTS (SELECT 1 FROM @ds_hk WHERE cho_ngoi_id IS NOT NULL AND phien_ban_gia_id IS NULL)
            THROW 50011, N'[ERR_KHONG_CO_BANG_GIA] Không tìm thấy phiên bản giá đang hoạt động cho tuyến, hạng chỗ và ngày khởi hành.', 1;

        IF EXISTS (SELECT 1 FROM @ds_hk WHERE cho_ngoi_id IS NULL)
        BEGIN
            SELECT TOP (1) @pbg_fallback_id = phien_ban_gia_id
            FROM @ds_hk
            WHERE phien_ban_gia_id IS NOT NULL
            ORDER BY stt ASC;

            UPDATE @ds_hk
            SET phien_ban_gia_id = @pbg_fallback_id,
                gia_goc = 0, so_tien_giam = 0, gia_ve = 0
            WHERE cho_ngoi_id IS NULL;
        END;

        UPDATE @ds_hk
        SET gia_goc = CAST(ROUND(CAST(@so_km AS DECIMAL(18,0)) * don_gia_km * he_so_tang, 0) AS DECIMAL(18,0)),
            gia_ve  = CAST(ROUND(ROUND(CAST(@so_km AS DECIMAL(18,0)) * don_gia_km * he_so_tang, 0) * (1.0 - ty_le_giam / 100.0), -3) AS DECIMAL(18,0))
        WHERE cho_ngoi_id IS NOT NULL;

        UPDATE @ds_hk
        SET so_tien_giam = CASE WHEN ty_le_giam = 0 OR gia_goc <= gia_ve THEN 0 ELSE gia_goc - gia_ve END
        WHERE cho_ngoi_id IS NOT NULL;

        -- 5. Tạo đơn đặt vé, xuất vé giữ chỗ, khóa đoạn ghế & Commit
        SELECT @tong_tien = ISNULL(SUM(gia_ve), 0) FROM @ds_hk;
        SET @ma_don = 'DDV-' + CONVERT(CHAR(8), @now, 112) + '-' + LEFT(REPLACE(CAST(NEWID() AS VARCHAR(36)), '-', ''), 8);

        INSERT INTO dbo.don_dat_ve (
            ma_don, nguoi_dat_id, ca_ban_ve_id, ho_ten_nguoi_dat, sdt_lien_he,
            email, kenh_ban, tong_tien, het_han_luc, trang_thai, tao_luc
        )
        VALUES (
            @ma_don, @nguoi_dat_id, @ca_ban_ve_id, @ho_ten_nguoi_dat, @sdt_lien_he,
            @email, @kenh_ban, @tong_tien, @het_han, 'GIU_CHO', @now
        );

        SET @don_dat_ve_id = SCOPE_IDENTITY();

        INSERT INTO dbo.ve (
            ma_ve, don_dat_ve_id, chuyen_tau_id, cho_ngoi_id,
            ga_di_id, ga_den_id, thu_tu_ga_di, thu_tu_ga_den,
            phien_ban_gia_id, doi_tuong_id, ho_ten_hk, loai_giay_to, so_giay_to, ngay_sinh_hk,
            gia_goc, so_tien_giam, gia_ve, trang_thai, soat_ve_luc
        )
        SELECT
            LEFT('VE-' + @mac_tau + '-' + LEFT(REPLACE(CAST(NEWID() AS VARCHAR(36)), '-', ''), 12), 30),
            @don_dat_ve_id, @chuyen_tau_id, hk.cho_ngoi_id,
            @ga_di_id, @ga_den_id, @thu_tu_ga_di, @thu_tu_ga_den,
            hk.phien_ban_gia_id, hk.doi_tuong_id, hk.ho_ten_hk, hk.loai_giay_to, hk.so_giay_to, hk.ngay_sinh_hk,
            hk.gia_goc, hk.so_tien_giam, hk.gia_ve, 'GIU_CHO', NULL
        FROM @ds_hk AS hk
        ORDER BY hk.stt ASC;

        INSERT INTO dbo.giu_cho_doan (chuyen_tau_id, cho_ngoi_id, thu_tu_doan, ve_id, het_han_luc)
        SELECT v.chuyen_tau_id, v.cho_ngoi_id, gs.value, v.id, @het_han
        FROM dbo.ve AS v
        CROSS APPLY GENERATE_SERIES(@thu_tu_ga_di, @thu_tu_ga_den - 1) AS gs
        WHERE v.don_dat_ve_id = @don_dat_ve_id
          AND v.cho_ngoi_id IS NOT NULL;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        DECLARE @err_num INT = ERROR_NUMBER();

        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        IF @err_num IN (2601, 2627)
            THROW 50001, N'[ERR_GHE_DA_GIU] Chỗ ngồi đã được giữ hoặc đã bán đồng thời trên ít nhất một đoạn giao nhau.', 1;

        THROW;
    END CATCH;

    -- 6. Trả kết quả đơn đặt vé & danh sách vé
    SELECT
        d.id AS don_dat_ve_id,
        d.ma_don,
        d.kenh_ban,
        d.ca_ban_ve_id,
        d.tong_tien,
        d.het_han_luc,
        d.trang_thai,
        d.tao_luc
    FROM dbo.don_dat_ve AS d
    WHERE d.id = @don_dat_ve_id;

    SELECT
        v.id AS ve_id,
        v.ma_ve,
        v.cho_ngoi_id,
        v.doi_tuong_id,
        dt.ma_doi_tuong,
        v.ho_ten_hk,
        v.phien_ban_gia_id,
        v.gia_goc,
        v.so_tien_giam,
        v.gia_ve,
        v.trang_thai
    FROM dbo.ve              AS v
    JOIN dbo.doi_tuong_khach AS dt ON dt.id = v.doi_tuong_id
    WHERE v.don_dat_ve_id = @don_dat_ve_id
    ORDER BY v.id ASC;
END;
GO

