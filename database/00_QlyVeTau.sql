USE master;
GO


IF DB_ID(N'quan_ly_ve_tau_hoa') IS NULL
BEGIN
    EXEC('CREATE DATABASE quan_ly_ve_tau_hoa');
END;
GO


ALTER DATABASE quan_ly_ve_tau_hoa
SET COMPATIBILITY_LEVEL = 160;
GO

PRINT N'Database quan_ly_ve_tau_hoa da san sang.';
GO