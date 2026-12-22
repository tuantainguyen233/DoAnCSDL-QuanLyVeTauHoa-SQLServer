
-- 07_Backup_Restore.sql : Sao lưu (.bak) và phục hồi CSDL quan_ly_ve_tau_hoa
-- Ý tưởng cả file (4 bước):
--   Bước 1: Đếm số dòng của 20 bảng trong CSDL gốc
--   Bước 2: Sao lưu CSDL gốc ra file .bak
--   Bước 3: Phục hồi file .bak thành một CSDL MỚI tên quan_ly_ve_tau_hoa_restore
--   Bước 4: Đếm lại số dòng 20 bảng ở CSDL mới và so với CSDL gốc -> phải KHỚP 100%
--
-- CÁCH CHẠY: bôi đen TOÀN BỘ file rồi bấm Run (file là 1 khối duy nhất, không có GO).
-- Nên chạy SAU khi đã sinh dữ liệu lớn (05_Index_Tuning.sql) để backup có dữ liệu thật.
-- ============================================================================
SET NOCOUNT ON;

-- >>> CHỈ CẦN SỬA DÒNG NÀY nếu cần: thư mục để lưu file .bak (phải kết thúc bằng dấu / hoặc \)
--   SQL Server chạy bằng Docker / Linux / Mac : '/var/opt/mssql/data/'
--   SQL Server cài trên Windows               : 'C:\Backup\'   (thư mục phải tạo sẵn)
DECLARE @thu_muc NVARCHAR(260) = N'/var/opt/mssql/data/';

DECLARE @db_goc  SYSNAME = N'quan_ly_ve_tau_hoa';
DECLARE @db_moi  SYSNAME = N'quan_ly_ve_tau_hoa_restore';
DECLARE @file_bak NVARCHAR(300) = @thu_muc + @db_goc + N'.bak';
DECLARE @sql NVARCHAR(MAX);

-- Hai bảng tạm để chứa số dòng của CSDL gốc và CSDL phục hồi
CREATE TABLE #goc (ten_bang SYSNAME, so_dong BIGINT);
CREATE TABLE #moi (ten_bang SYSNAME, so_dong BIGINT);

-- ----------------------------------------------------------------------------
-- BƯỚC 1: Đếm số dòng 20 bảng của CSDL gốc
-- ----------------------------------------------------------------------------
PRINT N'=== BƯỚC 1: Đếm số dòng CSDL gốc ===';
SET @sql = N'USE ' + QUOTENAME(@db_goc) + N';
    SELECT t.name, SUM(p.rows)
    FROM sys.tables t
    JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
    GROUP BY t.name;';
INSERT INTO #goc EXEC (@sql);

-- ----------------------------------------------------------------------------
-- BƯỚC 2: Sao lưu ra file .bak
--   INIT     : ghi đè file cũ (nếu đã có)
--   CHECKSUM : kiểm tra lỗi dữ liệu khi sao lưu
-- ----------------------------------------------------------------------------
PRINT N'=== BƯỚC 2: Sao lưu ra file: ' + @file_bak + N' ===';
BACKUP DATABASE quan_ly_ve_tau_hoa
    TO DISK = @file_bak
    WITH INIT, CHECKSUM, STATS = 25,
         NAME = N'Full backup quan_ly_ve_tau_hoa';

-- Kiểm tra file .bak có đọc được và không bị hỏng không
RESTORE VERIFYONLY FROM DISK = @file_bak WITH CHECKSUM;
PRINT N'-> File .bak hợp lệ.';

-- ----------------------------------------------------------------------------
-- BƯỚC 3: Phục hồi thành CSDL mới (không đụng tới CSDL gốc)
--   Vì CSDL mới cần file dữ liệu riêng, ta dùng MOVE để đổi tên file .mdf / .ldf
-- ----------------------------------------------------------------------------
PRINT N'=== BƯỚC 3: Phục hồi thành CSDL ' + @db_moi + N' ===';

-- Nếu CSDL phục hồi đã tồn tại (chạy lần 2) thì xóa đi làm lại
IF DB_ID(@db_moi) IS NOT NULL
BEGIN
    SET @sql = N'ALTER DATABASE ' + QUOTENAME(@db_moi) + N' SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
                 DROP DATABASE ' + QUOTENAME(@db_moi) + N';';
    EXEC (@sql);
END;

-- Lấy tên file logic của CSDL gốc để ghép câu lệnh MOVE
DECLARE @move NVARCHAR(MAX) = N'';
SELECT @move += N', MOVE N''' + name + N''' TO N'''
              + @thu_muc + @db_moi
              + CASE WHEN type = 1 THEN N'_log.ldf' ELSE N'.mdf' END + N''''
FROM sys.master_files
WHERE database_id = DB_ID(@db_goc);

SET @sql = N'RESTORE DATABASE ' + QUOTENAME(@db_moi)
         + N' FROM DISK = N''' + @file_bak + N''' WITH REPLACE, STATS = 25' + @move + N';';
EXEC (@sql);

-- ----------------------------------------------------------------------------
-- BƯỚC 4: Đếm số dòng CSDL phục hồi rồi so sánh với CSDL gốc
-- ----------------------------------------------------------------------------
PRINT N'=== BƯỚC 4: So sánh số dòng 20 bảng ===';
SET @sql = N'USE ' + QUOTENAME(@db_moi) + N';
    SELECT t.name, SUM(p.rows)
    FROM sys.tables t
    JOIN sys.partitions p ON p.object_id = t.object_id AND p.index_id IN (0, 1)
    GROUP BY t.name;';
INSERT INTO #moi EXEC (@sql);

-- Bảng so sánh (chụp màn hình đưa vào báo cáo)
SELECT
    COALESCE(g.ten_bang, m.ten_bang) AS ten_bang,
    g.so_dong                        AS dong_csdl_goc,
    m.so_dong                        AS dong_sau_restore,
    CASE WHEN g.so_dong = m.so_dong THEN N'KHỚP' ELSE N'LỆCH' END AS ket_qua
FROM #goc g
FULL JOIN #moi m ON m.ten_bang = g.ten_bang
ORDER BY ten_bang;

-- Kết luận gọn: bao nhiêu bảng khớp / tổng số bảng
SELECT
    COUNT(*)                                                        AS tong_so_bang,
    SUM(CASE WHEN g.so_dong = m.so_dong THEN 1 ELSE 0 END)          AS so_bang_khop,
    SUM(g.so_dong)                                                  AS tong_dong_goc,
    SUM(m.so_dong)                                                  AS tong_dong_sau_restore,
    CASE WHEN COUNT(*) = SUM(CASE WHEN g.so_dong = m.so_dong THEN 1 ELSE 0 END)
         THEN N'PHỤC HỒI KHỚP 100% DỮ LIỆU' ELSE N'CÓ BẢNG BỊ LỆCH - KIỂM TRA LẠI' END AS ket_luan
FROM #goc g
FULL JOIN #moi m ON m.ten_bang = g.ten_bang;

DROP TABLE #goc;
DROP TABLE #moi;

-- Thông tin file .bak vừa tạo (ngày giờ, dung lượng) - đưa vào báo cáo
SELECT TOP (1)
    bs.database_name, bs.backup_start_date, bs.backup_finish_date,
    CAST(bs.backup_size / 1024.0 / 1024.0 AS DECIMAL(10,2)) AS dung_luong_mb,
    bmf.physical_device_name AS duong_dan_file_bak
FROM msdb.dbo.backupset bs
JOIN msdb.dbo.backupmediafamily bmf ON bmf.media_set_id = bs.media_set_id
WHERE bs.database_name = N'quan_ly_ve_tau_hoa'
ORDER BY bs.backup_finish_date DESC;

-- ============================================================================
-- GHI CHÚ
-- 1) Muốn lấy file .bak ra máy Mac (nếu SQL Server chạy trong Docker), mở Terminal:
--        docker ps                                  -- xem tên container
--        docker cp sqlserver:/var/opt/mssql/data/quan_ly_ve_tau_hoa.bak ~/Documents/
--    Nộp bài nhớ kèm file .bak này.
--
-- 2) Xóa CSDL phục hồi khi không cần nữa (bỏ dấu comment rồi chạy):
--        USE master;
--        DROP DATABASE quan_ly_ve_tau_hoa_restore;
--
-- 3) Khi demo cho thầy cô: chạy file, chụp 2 bảng kết quả ở Bước 4
--    (bảng 20 dòng và dòng kết luận "PHỤC HỒI KHỚP 100% DỮ LIỆU").
-- ============================================================================