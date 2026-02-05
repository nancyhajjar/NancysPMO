USE NancysPMO;
GO
DECLARE @Email NVARCHAR(100), @Role NVARCHAR(50), @RBACRole NVARCHAR(50);
DECLARE AssignRoleCursor CURSOR FOR SELECT email, role FROM dbo.Employee WHERE is_active = 1;
OPEN AssignRoleCursor;
FETCH NEXT FROM AssignRoleCursor INTO @Email, @Role;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @RBACRole = CASE 
        WHEN @Role = 'Project Manager' THEN 'PMOManager'
        WHEN @Role = 'Developer' THEN 'Developer'
        WHEN @Role = 'Designer' THEN 'Designer'
        WHEN @Role = 'QA Analyst' THEN 'QAAnalyst'
        WHEN @Role = 'Business Analyst' THEN 'BusinessAnalyst'
        ELSE 'ReadOnlyReporter'
    END;
    EXEC('ALTER ROLE ' + @RBACRole + ' ADD MEMBER [' + @Email + '];');
    FETCH NEXT FROM AssignRoleCursor INTO @Email, @Role;
END
CLOSE AssignRoleCursor;
DEALLOCATE AssignRoleCursor;
PRINT 'Roles assigned.';
GO
