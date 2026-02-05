USE NancysPMO;
GO

SELECT 
    employeeID,
    email AS Username,
    'NancyPass' + CAST(employeeID AS NVARCHAR(10)) AS PlainPassword
FROM dbo.Employee
WHERE is_active = 1
ORDER BY employeeID; 