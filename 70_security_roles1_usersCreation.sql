USE NancysPMO;
GO
DECLARE @Email NVARCHAR(100);
DECLARE EmployeeCursor CURSOR FOR SELECT email FROM dbo.Employee WHERE is_active = 1;
OPEN EmployeeCursor;
FETCH NEXT FROM EmployeeCursor INTO @Email;
WHILE @@FETCH_STATUS = 0
BEGIN
    EXEC('CREATE USER [' + @Email + '] WITHOUT LOGIN;');
    FETCH NEXT FROM EmployeeCursor INTO @Email;
END
CLOSE EmployeeCursor;
DEALLOCATE EmployeeCursor;
PRINT 'Users created.';
GO

