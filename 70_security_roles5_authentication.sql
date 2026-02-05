CREATE OR ALTER PROCEDURE dbo.sp_AuthenticateUser
    @email NVARCHAR(100),
    @password NVARCHAR(100)
AS
BEGIN
    IF EXISTS (
        SELECT 1 FROM dbo.Employee
        WHERE email = @email
          AND is_active = 1
          AND password_hash = HASHBYTES('SHA2_256', salt + CAST(@password AS VARBINARY(MAX)))
    )
    BEGIN
        SELECT 'Login successful' AS Result, employeeID, firstName + ' ' + lastName AS FullName
        FROM dbo.Employee
        WHERE email = @email;
    END
    ELSE
    BEGIN
        SELECT 'Invalid credentials' AS Result;
    END
END;
GO
