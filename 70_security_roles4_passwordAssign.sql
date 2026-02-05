/*******************************************************************************
  Nancy's PMO Database - Add Unique Passwords with Salt for Users
  File: 75_add_passwords.sql
  Description: Adds salt and password_hash columns to the Employee table. Generates a unique password and salt for each active employee, then hashes the password with the salt.
  Security: Uses SHA-256 hashing with a unique salt per employee. Unique password: 'NancyPass' + employeeID (e.g., 'NancyPass1').
*******************************************************************************/

USE NancysPMO;
GO

-- 1. Add salt and password_hash columns to Employee table (if they don't exist)
IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('dbo.Employee') AND name = 'salt')
BEGIN
    ALTER TABLE dbo.Employee
    ADD salt VARBINARY(16) NULL;  -- 16 bytes for salt
END

IF NOT EXISTS (SELECT 1 FROM sys.columns WHERE object_id = OBJECT_ID('dbo.Employee') AND name = 'password_hash')
BEGIN
    ALTER TABLE dbo.Employee
    ADD password_hash VARBINARY(64) NULL;  -- SHA-256 produces 32 bytes, but allow extra
END
GO

-- 2. Generate unique salt and hashed password for each active employee
-- Unique password: 'NancyPass' + employeeID (e.g., 'NancyPass1' for employeeID=1)
-- Salt: Randomly generated per employee, used consistently in hash
WITH SaltedPasswords AS (
    SELECT 
        employeeID, 
        CRYPT_GEN_RANDOM(16) AS new_salt,  -- Generate unique salt
        'NancyPass' + CAST(employeeID AS NVARCHAR(10)) AS plain_password  -- Generate unique password
    FROM dbo.Employee
    WHERE is_active = 1
)
UPDATE e
SET 
    e.salt = sp.new_salt,
    e.password_hash = HASHBYTES('SHA2_256', sp.new_salt + CAST(sp.plain_password AS VARBINARY(MAX)))  -- Hash: salt + password (cast to VARBINARY)
FROM dbo.Employee e
INNER JOIN SaltedPasswords sp ON e.employeeID = sp.employeeID;
GO 

-- 3. Verification: Check that salts and passwords were added (do not run in production; for testing only)
-- This shows the email, employeeID, and flags indicating if salt/password_hash are set (without revealing values).
SELECT 
    employeeID,
    email,
    CASE WHEN salt IS NOT NULL THEN 'Salt Set' ELSE 'No Salt' END AS SaltStatus,
    CASE WHEN password_hash IS NOT NULL THEN 'Password Set' ELSE 'No Password' END AS PasswordStatus
FROM dbo.Employee
WHERE is_active = 1
ORDER BY employeeID;
GO

PRINT 'Unique passwords with salt added successfully for all active employees.';
GO
