/*******************************************************************************
  Nancy's PMO Database - Initialization
  File: 00_database_init.sql
  Description: Creates database and sets basic configurations
*******************************************************************************/

-- Check if database exists, drop if needed (for clean start)
USE master;
GO

IF EXISTS (SELECT name FROM sys.databases WHERE name = 'NancysPMO')
BEGIN
    ALTER DATABASE NancysPMO SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE NancysPMO;
END
GO

CREATE DATABASE NancysPMO;
GO

USE NancysPMO;
GO

-- Set compatibility level for SQL Server 2025 features
ALTER DATABASE NancysPMO SET COMPATIBILITY_LEVEL = 170;
GO

-- Enable necessary features, standards
ALTER DATABASE NancysPMO SET RECOVERY SIMPLE;
ALTER DATABASE NancysPMO SET AUTO_UPDATE_STATISTICS ON;
ALTER DATABASE NancysPMO SET ANSI_NULLS ON;
ALTER DATABASE NancysPMO SET ANSI_PADDING ON;
ALTER DATABASE NancysPMO SET ANSI_WARNINGS ON;
ALTER DATABASE NancysPMO SET ARITHABORT ON;
ALTER DATABASE NancysPMO SET CONCAT_NULL_YIELDS_NULL ON;
ALTER DATABASE NancysPMO SET QUOTED_IDENTIFIER ON;
ALTER DATABASE NancysPMO SET NUMERIC_ROUNDABORT OFF;

PRINT 'Database NancysPMO created and configured successfully.';
GO