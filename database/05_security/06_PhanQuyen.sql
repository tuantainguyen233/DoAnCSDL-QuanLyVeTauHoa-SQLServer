
-- 06_PhanQuyen.sql : 04 Database Roles tương ứng 4 vai trò hệ thống A01–A04
--   role_quan_tri        <-> A01  Quản trị hệ thống
--   role_dieu_do         <-> A02  Điều độ
--   role_nhan_vien_ban_ve<-> A03  Nhân viên bán vé
--   role_khach_hang      <-> A04  Khách hàng
--
-- Nguyên tắc:
--  1. Quyền tối thiểu: chỉ GRANT những gì vai trò cần.
--  2. Thao tác ghi nghiệp vụ (bán vé, thanh toán, hoàn/đổi) đi qua STORED PROCEDURE.
--     Role chỉ cần EXECUTE; việc ghi vào bảng nhờ Ownership Chaining (cùng chủ sở hữu dbo),
--     nên role KHÔNG cần quyền INSERT/UPDATE trực tiếp lên bảng.
--  3. Báo cáo đọc qua VIEW (vw_*): role chỉ cần SELECT trên view, không cần quyền bảng gốc.
--  4. DENY luôn thắng GRANT: dùng để chặn đọc mat_khau_hash và chặn sửa/xóa Audit Log
--     ngay cả với Quản trị.
-- Chạy SAU khi đã có bảng, View (03) và Stored Procedure (02).
-- ============================================================================
USE quan_ly_ve_tau_hoa;
GO

-- ============================================================================
-- PHẦN 1: TẠO 04 ROLE
-- ============================================================================
IF DATABASE_PRINCIPAL_ID('role_quan_tri')         IS NULL CREATE ROLE role_quan_tri;
IF DATABASE_PRINCIPAL_ID('role_dieu_do')          IS NULL CREATE ROLE role_dieu_do;
IF DATABASE_PRINCIPAL_ID('role_nhan_vien_ban_ve') IS NULL CREATE ROLE role_nhan_vien_ban_ve;
IF DATABASE_PRINCIPAL_ID('role_khach_hang')       IS NULL CREATE ROLE role_khach_hang;
GO

-- ============================================================================
-- PHẦN 2: A01 - QUẢN TRỊ (toàn quyền nghiệp vụ trên schema dbo, trừ dữ liệu nhạy cảm)
-- ============================================================================
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE, VIEW DEFINITION ON SCHEMA::dbo TO role_quan_tri;
GO

-- ============================================================================
-- PHẦN 3: A02 - ĐIỀU ĐỘ
--   Quản lý danh mục hạ tầng & lịch chạy; xem báo cáo; KHÔNG đụng vé/thanh toán.
-- ============================================================================
-- Đọc danh mục + lịch chạy
GRANT SELECT ON dbo.tinh_tp            TO role_dieu_do;
GRANT SELECT ON dbo.ga_tau             TO role_dieu_do;
GRANT SELECT ON dbo.tuyen_duong_sat    TO role_dieu_do;
GRANT SELECT ON dbo.lo_trinh_tuyen     TO role_dieu_do;
GRANT SELECT ON dbo.hang_cho           TO role_dieu_do;
GRANT SELECT ON dbo.doi_tuong_khach    TO role_dieu_do;
-- Đọc + ghi lịch chạy, toa xe, chỗ ngồi, bảng giá (không DELETE, theo BR15 NO ACTION)
GRANT SELECT, INSERT, UPDATE ON dbo.chuyen_tau         TO role_dieu_do;
GRANT SELECT, INSERT, UPDATE ON dbo.chuyen_tau_toa_xe  TO role_dieu_do;
GRANT SELECT, INSERT, UPDATE ON dbo.lich_trinh_ga      TO role_dieu_do;
GRANT SELECT, INSERT, UPDATE ON dbo.toa_xe             TO role_dieu_do;
GRANT SELECT, INSERT, UPDATE ON dbo.cho_ngoi           TO role_dieu_do;
GRANT SELECT, INSERT, UPDATE ON dbo.phien_ban_gia      TO role_dieu_do;
-- Báo cáo (qua View)
GRANT SELECT ON dbo.vw_chi_tiet_ve            TO role_dieu_do;
GRANT SELECT ON dbo.vw_doanh_thu_theo_ngay    TO role_dieu_do;
GRANT SELECT ON dbo.vw_doanh_thu_theo_chuyen  TO role_dieu_do;
GRANT SELECT ON dbo.vw_lap_day_theo_doan      TO role_dieu_do;
GRANT SELECT ON dbo.vw_ve_giu_cho_qua_han     TO role_dieu_do;
GO

-- ============================================================================
-- PHẦN 4: A03 - NHÂN VIÊN BÁN VÉ
--   Đọc danh mục; xem sơ đồ chỗ & vé qua View; ghi nghiệp vụ qua Stored Procedure.
-- ============================================================================
GRANT SELECT ON dbo.tinh_tp            TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.ga_tau             TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.tuyen_duong_sat    TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.lo_trinh_tuyen     TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.hang_cho           TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.toa_xe             TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.cho_ngoi           TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.chuyen_tau         TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.chuyen_tau_toa_xe  TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.lich_trinh_ga      TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.phien_ban_gia      TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.doi_tuong_khach    TO role_nhan_vien_ban_ve;
-- View phục vụ quầy
GRANT SELECT ON dbo.vw_chi_tiet_ve         TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.vw_lap_day_theo_doan   TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.vw_doi_soat_ca         TO role_nhan_vien_ban_ve;
GRANT SELECT ON dbo.vw_ve_giu_cho_qua_han  TO role_nhan_vien_ban_ve;
-- Chặn ghi trực tiếp lên bảng nghiệp vụ: bắt buộc đi qua Stored Procedure
DENY INSERT, UPDATE, DELETE ON dbo.ve               TO role_nhan_vien_ban_ve;
DENY INSERT, UPDATE, DELETE ON dbo.don_dat_ve       TO role_nhan_vien_ban_ve;
DENY INSERT, UPDATE, DELETE ON dbo.giu_cho_doan     TO role_nhan_vien_ban_ve;
DENY INSERT, UPDATE, DELETE ON dbo.thanh_toan       TO role_nhan_vien_ban_ve;
DENY INSERT, UPDATE, DELETE ON dbo.yeu_cau_hoan_doi TO role_nhan_vien_ban_ve;
DENY INSERT, UPDATE, DELETE ON dbo.ca_ban_ve        TO role_nhan_vien_ban_ve;
GO

-- ============================================================================
-- PHẦN 5: A04 - KHÁCH HÀNG
--   Chỉ tra cứu chuyến/ga/giá; mọi thao tác đặt vé qua Stored Procedure.
-- ============================================================================
GRANT SELECT ON dbo.tinh_tp            TO role_khach_hang;
GRANT SELECT ON dbo.ga_tau             TO role_khach_hang;
GRANT SELECT ON dbo.tuyen_duong_sat    TO role_khach_hang;
GRANT SELECT ON dbo.lo_trinh_tuyen     TO role_khach_hang;
GRANT SELECT ON dbo.hang_cho           TO role_khach_hang;
GRANT SELECT ON dbo.chuyen_tau         TO role_khach_hang;
GRANT SELECT ON dbo.lich_trinh_ga      TO role_khach_hang;
GRANT SELECT ON dbo.phien_ban_gia      TO role_khach_hang;
GRANT SELECT ON dbo.doi_tuong_khach    TO role_khach_hang;
GRANT SELECT ON dbo.vw_lap_day_theo_doan TO role_khach_hang;   -- xem còn chỗ trống hay không
GO

-- ============================================================================
-- PHẦN 6: DENY DÙNG CHUNG (thắng mọi GRANT, kể cả của Quản trị)
-- ============================================================================
-- 6.1 Không ai đọc được mật khẩu băm. (Hệ quả: SELECT * trên nguoi_dung sẽ lỗi;
--     phải liệt kê cột cần đọc.)
DENY SELECT ON dbo.nguoi_dung (mat_khau_hash)
    TO role_quan_tri, role_dieu_do, role_nhan_vien_ban_ve, role_khach_hang;

-- 6.2 Audit Log bất biến: không ai ghi/sửa/xóa trực tiếp.
--     Trigger vẫn ghi được vì chạy theo chuỗi sở hữu (Ownership Chaining).
DENY INSERT, UPDATE, DELETE ON dbo.lich_su_audit
    TO role_quan_tri, role_dieu_do, role_nhan_vien_ban_ve, role_khach_hang;
GO

-- ============================================================================
-- PHẦN 7: EXECUTE TRÊN STORED PROCEDURE (đủ 06 SP lõi + 03 SP vận hành)
--   - role_quan_tri đã có GRANT EXECUTE ON SCHEMA::dbo ở Phần 2.
--   - Chỉ cấp cho thủ tục đã tồn tại (tránh lỗi nếu chạy trước khi nạp SP).
-- ============================================================================
DECLARE @ds TABLE (ten_role SYSNAME, ten_proc SYSNAME);
INSERT INTO @ds (ten_role, ten_proc) VALUES
    -- A02 - Điều độ
    ('role_dieu_do',          'sp_tim_cho_trong'),
    ('role_dieu_do',          'sp_giai_phong_het_han'),
    -- A03 - Nhân viên bán vé (đủ 6 SP lõi + 3 SP vận hành)
    ('role_nhan_vien_ban_ve', 'sp_tim_cho_trong'),
    ('role_nhan_vien_ban_ve', 'sp_tao_giu_cho'),
    ('role_nhan_vien_ban_ve', 'sp_xac_nhan_thanh_toan'),
    ('role_nhan_vien_ban_ve', 'sp_hoan_ve'),
    ('role_nhan_vien_ban_ve', 'sp_doi_ve'),
    ('role_nhan_vien_ban_ve', 'sp_soat_ve'),
    ('role_nhan_vien_ban_ve', 'sp_mo_ca'),
    ('role_nhan_vien_ban_ve', 'sp_dong_ca'),
    ('role_nhan_vien_ban_ve', 'sp_giai_phong_het_han'),
    -- A04 - Khách hàng (tra cứu, đặt giữ chỗ, thanh toán, hoàn/đổi online)
    ('role_khach_hang',       'sp_tim_cho_trong'),
    ('role_khach_hang',       'sp_tao_giu_cho'),
    ('role_khach_hang',       'sp_xac_nhan_thanh_toan'),
    ('role_khach_hang',       'sp_hoan_ve'),
    ('role_khach_hang',       'sp_doi_ve');

DECLARE @sql NVARCHAR(MAX) = (
    SELECT STRING_AGG(CAST(N'GRANT EXECUTE ON dbo.' + QUOTENAME(ten_proc) + N' TO ' + QUOTENAME(ten_role) + N';' AS NVARCHAR(MAX)), CHAR(10))
    FROM @ds WHERE OBJECT_ID(N'dbo.' + ten_proc, 'P') IS NOT NULL
);
IF @sql IS NOT NULL EXEC (@sql);

SELECT N'CHƯA CÓ THỦ TỤC - bỏ qua' AS canh_bao, ten_role, ten_proc
FROM @ds WHERE OBJECT_ID(N'dbo.' + ten_proc, 'P') IS NULL;
GO

-- ============================================================================
-- PHẦN 8: USER KIỂM THỬ (không cần Login) & GẮN VÀO ROLE
-- Khi triển khai thật: CREATE LOGIN ... rồi CREATE USER ... FOR LOGIN ... (xem ghi chú cuối file).
-- ============================================================================
IF DATABASE_PRINCIPAL_ID('u_quan_tri')  IS NULL CREATE USER u_quan_tri  WITHOUT LOGIN;
IF DATABASE_PRINCIPAL_ID('u_dieu_do')   IS NULL CREATE USER u_dieu_do   WITHOUT LOGIN;
IF DATABASE_PRINCIPAL_ID('u_nhan_vien') IS NULL CREATE USER u_nhan_vien WITHOUT LOGIN;
IF DATABASE_PRINCIPAL_ID('u_khach_hang') IS NULL CREATE USER u_khach_hang WITHOUT LOGIN;

IF IS_ROLEMEMBER('role_quan_tri',         'u_quan_tri')   <> 1 ALTER ROLE role_quan_tri         ADD MEMBER u_quan_tri;
IF IS_ROLEMEMBER('role_dieu_do',          'u_dieu_do')    <> 1 ALTER ROLE role_dieu_do          ADD MEMBER u_dieu_do;
IF IS_ROLEMEMBER('role_nhan_vien_ban_ve', 'u_nhan_vien')  <> 1 ALTER ROLE role_nhan_vien_ban_ve ADD MEMBER u_nhan_vien;
IF IS_ROLEMEMBER('role_khach_hang',       'u_khach_hang') <> 1 ALTER ROLE role_khach_hang       ADD MEMBER u_khach_hang;
GO

-- ============================================================================
-- PHẦN 9: KIỂM THỬ BẰNG EXECUTE AS USER
-- Mỗi dòng: user, câu lệnh thử, kết quả mong đợi (OK = được phép, CHAN = bị chặn).
-- Câu lệnh không làm thay đổi dữ liệu (UPDATE/DELETE đều WHERE 1 = 0).
-- Cột ket_luan = PASS khi kết quả thực tế đúng mong đợi. Chụp bảng này đưa vào báo cáo.
-- ============================================================================
SET NOCOUNT ON;
CREATE TABLE #kt (
    id INT IDENTITY(1,1) PRIMARY KEY,
    ten_user SYSNAME, mo_ta NVARCHAR(120), cau_lenh NVARCHAR(400),
    mong_doi VARCHAR(5), thuc_te VARCHAR(5) NULL, loi NVARCHAR(300) NULL
);

INSERT INTO #kt (ten_user, mo_ta, cau_lenh, mong_doi) VALUES
 -- A01
 ('u_quan_tri',   N'Quản trị đọc thanh_toan',           N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.thanh_toan;',                 'OK'),
 ('u_quan_tri',   N'Quản trị đọc mat_khau_hash',        N'DECLARE @x INT; SELECT @x = COUNT(mat_khau_hash) FROM dbo.nguoi_dung;',     'CHAN'),
 ('u_quan_tri',   N'Quản trị xóa Audit Log',            N'DELETE FROM dbo.lich_su_audit WHERE 1 = 0;',                                'CHAN'),
 ('u_quan_tri',   N'Quản trị sửa Audit Log',            N'UPDATE dbo.lich_su_audit SET ten_bang = ten_bang WHERE 1 = 0;',             'CHAN'),
 -- A02
 ('u_dieu_do',    N'Điều độ đọc chuyen_tau',            N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.chuyen_tau;',                 'OK'),
 ('u_dieu_do',    N'Điều độ sửa chuyen_tau',            N'UPDATE dbo.chuyen_tau SET trang_thai = trang_thai WHERE 1 = 0;',            'OK'),
 ('u_dieu_do',    N'Điều độ đọc View doanh thu',        N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.vw_doanh_thu_theo_ngay;',     'OK'),
 ('u_dieu_do',    N'Điều độ đọc bảng thanh_toan',       N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.thanh_toan;',                 'CHAN'),
 ('u_dieu_do',    N'Điều độ sửa bảng ve',               N'UPDATE dbo.ve SET trang_thai = trang_thai WHERE 1 = 0;',                    'CHAN'),
 ('u_dieu_do',    N'Điều độ đọc mat_khau_hash',         N'DECLARE @x INT; SELECT @x = COUNT(mat_khau_hash) FROM dbo.nguoi_dung;',     'CHAN'),
 -- A03
 ('u_nhan_vien',  N'NV đọc danh mục ga_tau',            N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.ga_tau;',                     'OK'),
 ('u_nhan_vien',  N'NV đọc View vw_chi_tiet_ve',        N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.vw_chi_tiet_ve;',             'OK'),
 ('u_nhan_vien',  N'NV đọc View vw_doi_soat_ca',        N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.vw_doi_soat_ca;',             'OK'),
 ('u_nhan_vien',  N'NV sửa trực tiếp bảng ve',          N'UPDATE dbo.ve SET trang_thai = trang_thai WHERE 1 = 0;',                    'CHAN'),
 ('u_nhan_vien',  N'NV xóa trực tiếp thanh_toan',       N'DELETE FROM dbo.thanh_toan WHERE 1 = 0;',                                   'CHAN'),
 ('u_nhan_vien',  N'NV đọc Audit Log',                  N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.lich_su_audit;',              'CHAN'),
 ('u_nhan_vien',  N'NV đọc mat_khau_hash',              N'DECLARE @x INT; SELECT @x = COUNT(mat_khau_hash) FROM dbo.nguoi_dung;',     'CHAN'),
 -- A04
 ('u_khach_hang', N'Khách tra cứu ga_tau',              N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.ga_tau;',                     'OK'),
 ('u_khach_hang', N'Khách tra cứu chuyen_tau',          N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.chuyen_tau;',                 'OK'),
 ('u_khach_hang', N'Khách xem chỗ trống theo đoạn',     N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.vw_lap_day_theo_doan;',       'OK'),
 ('u_khach_hang', N'Khách đọc bảng ve (vé người khác)', N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.ve;',                         'CHAN'),
 ('u_khach_hang', N'Khách đọc thanh_toan',              N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.thanh_toan;',                 'CHAN'),
 ('u_khach_hang', N'Khách đọc nguoi_dung',              N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.nguoi_dung;',                 'CHAN'),
 ('u_khach_hang', N'Khách đọc View chi tiết vé',        N'DECLARE @x INT; SELECT @x = COUNT(*) FROM dbo.vw_chi_tiet_ve;',             'CHAN');

DECLARE @i INT = 1, @max INT = (SELECT MAX(id) FROM #kt);
DECLARE @u SYSNAME, @q NVARCHAR(400), @kq VARCHAR(5), @err NVARCHAR(300);

WHILE @i <= @max
BEGIN
    SELECT @u = ten_user, @q = cau_lenh FROM #kt WHERE id = @i;
    SET @kq = NULL; SET @err = NULL;

    EXECUTE AS USER = @u;
    BEGIN TRY
        EXEC (@q);
        SET @kq = 'OK';
    END TRY
    BEGIN CATCH
        SET @kq = 'CHAN';
        SET @err = LEFT(ERROR_MESSAGE(), 300);
    END CATCH;
    REVERT;

    UPDATE #kt SET thuc_te = @kq, loi = @err WHERE id = @i;
    SET @i += 1;
END;

SELECT id, ten_user, mo_ta, mong_doi, thuc_te,
       CASE WHEN mong_doi = thuc_te THEN 'PASS' ELSE '*** FAIL ***' END AS ket_luan,
       loi
FROM #kt ORDER BY id;

DROP TABLE #kt;
GO

-- ============================================================================
-- PHẦN 10: BẢNG TỔNG HỢP QUYỀN HIỆN TẠI (đưa vào báo cáo)
-- ============================================================================
SELECT
    pr.name                       AS ten_role,
    dp.state_desc                 AS trang_thai_quyen,   -- GRANT / DENY
    dp.permission_name            AS quyen,
    CASE dp.class WHEN 0 THEN N'DATABASE'
                  WHEN 1 THEN OBJECT_SCHEMA_NAME(dp.major_id) + N'.' + OBJECT_NAME(dp.major_id)
                             + CASE WHEN dp.minor_id > 0 THEN N'(' + COL_NAME(dp.major_id, dp.minor_id) + N')' ELSE N'' END
                  WHEN 3 THEN N'SCHEMA::' + SCHEMA_NAME(dp.major_id) END AS doi_tuong
FROM sys.database_permissions dp
JOIN sys.database_principals pr ON pr.principal_id = dp.grantee_principal_id
WHERE pr.name IN ('role_quan_tri', 'role_dieu_do', 'role_nhan_vien_ban_ve', 'role_khach_hang')
ORDER BY pr.name, dp.state_desc, doi_tuong, dp.permission_name;
GO

-- ============================================================================
-- GHI CHÚ TRIỂN KHAI THẬT (tùy chọn, chạy ở mức server rồi tạo user trong DB)
--   USE master;
--   CREATE LOGIN nv_banve_hn WITH PASSWORD = N'<mật khẩu mạnh>', CHECK_POLICY = ON;
--   USE quan_ly_ve_tau_hoa;
--   CREATE USER nv_banve_hn FOR LOGIN nv_banve_hn;
--   ALTER ROLE role_nhan_vien_ban_ve ADD MEMBER nv_banve_hn;
--
-- LƯU Ý: Ownership Chaining chỉ hoạt động khi thủ tục KHÔNG dùng SQL động (EXEC(@sql) /
-- sp_executesql). Nếu thủ tục nào dùng SQL động để ghi bảng, phải thêm WITH EXECUTE AS OWNER
-- cho thủ tục đó, nếu không role chỉ có EXECUTE sẽ bị lỗi quyền.
-- ============================================================================