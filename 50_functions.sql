/*******************************************************************************
  Nancy's PMO Database - Functions
  File: 50_functions.sql
  Description: User-defined functions for computations, validations, and preprocessing.
  Includes fixes for non-existent columns, added SCHEMABINDING, input validation, and 2 new functions for completeness.
*******************************************************************************/
USE NancysPMO;
GO

-- 1. COMPUTATION: Calculate project completion percentage
CREATE OR ALTER FUNCTION dbo.fn_CalculateProjectCompletion(@projectID INT)
RETURNS DECIMAL(5,2)
WITH SCHEMABINDING
AS
BEGIN
    IF NOT EXISTS (SELECT 1 FROM dbo.Project WHERE projectID = @projectID)
        RETURN 0.00;
    
    DECLARE @completion DECIMAL(5,2);
    
    SELECT @completion = AVG(t.completionPercentage)
    FROM dbo.Task t
    INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID
    WHERE s.projectID = @projectID
      AND t.status != 'Cancelled';
    
    RETURN ISNULL(@completion, 0.00);
END;
GO

-- 2. COMPUTATION: Calculate risk score with categorization
CREATE OR ALTER FUNCTION dbo.fn_CalculateRiskScore(@probability INT, @impact INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN (
    SELECT 
        @probability * @impact AS severityScore,
        CASE 
            WHEN @probability * @impact <= 3 THEN 'Low'
            WHEN @probability * @impact <= 6 THEN 'Medium'
            ELSE 'High'
        END AS riskCategory,
        CASE 
            WHEN @probability * @impact >= 12 THEN 'Immediate Action Required'
            WHEN @probability * @impact >= 8 THEN 'Schedule Review Meeting'
            WHEN @probability * @impact >= 4 THEN 'Monitor Closely'
            ELSE 'Routine Monitoring'
        END AS recommendedAction
    WHERE @probability BETWEEN 1 AND 5 AND @impact BETWEEN 1 AND 5
);
GO

-- 3. VALIDATION: Check if employee is overloaded (40-hour weekly limit)
CREATE OR ALTER FUNCTION dbo.fn_CheckEmployeeWorkload(
    @employeeID INT, 
    @weekStartDate DATE, 
    @additionalHours DECIMAL(4,2) = 0
)
RETURNS BIT
AS
BEGIN
    IF NOT EXISTS (SELECT 1 FROM dbo.Employee WHERE employeeID = @employeeID)
        RETURN 0;
    
    DECLARE @totalHours DECIMAL(6,2);
    DECLARE @isOverloaded BIT = 0;
    
    SELECT @totalHours = SUM(te.hoursLogged)
    FROM dbo.TimeEntry te
    WHERE te.employeeID = @employeeID
      AND te.dateWorked >= @weekStartDate
      AND te.dateWorked < DATEADD(DAY, 7, @weekStartDate);
    
    SET @totalHours = ISNULL(@totalHours, 0) + @additionalHours;
    
    IF @totalHours > 40
        SET @isOverloaded = 1;
    
    RETURN @isOverloaded;
END;
GO

-- 4. COMPUTATION: Calculate project budget variance
CREATE OR ALTER FUNCTION dbo.fn_CalculateBudgetVariance(@projectID INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN (
    SELECT 
        p.projectID,
        p.allocatedBudget,
        ISNULL((
            SELECT SUM(te.hoursLogged * e.hourlyRate)
            FROM dbo.TimeEntry te
            INNER JOIN dbo.Employee e ON te.employeeID = e.employeeID
            INNER JOIN dbo.Task t ON te.taskID = t.taskID
            INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID
            WHERE s.projectID = p.projectID AND te.billable = 1
        ), 0) AS actualCost,
        (p.allocatedBudget - ISNULL((
            SELECT SUM(te.hoursLogged * e.hourlyRate)
            FROM dbo.TimeEntry te
            INNER JOIN dbo.Employee e ON te.employeeID = e.employeeID
            INNER JOIN dbo.Task t ON te.taskID = t.taskID
            INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID
            WHERE s.projectID = p.projectID AND te.billable = 1
        ), 0)) AS budgetRemaining,
        CASE 
            WHEN p.allocatedBudget = 0 THEN NULL
            ELSE (ISNULL((
                SELECT SUM(te.hoursLogged * e.hourlyRate)
                FROM dbo.TimeEntry te
                INNER JOIN dbo.Employee e ON te.employeeID = e.employeeID
                INNER JOIN dbo.Task t ON te.taskID = t.taskID
                INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID
                WHERE s.projectID = p.projectID AND te.billable = 1
            ), 0) / p.allocatedBudget) * 100
        END AS budgetUtilizationPercent,
        CASE 
            WHEN ISNULL((
                SELECT SUM(te.hoursLogged * e.hourlyRate)
                FROM dbo.TimeEntry te
                INNER JOIN dbo.Employee e ON te.employeeID = e.employeeID
                INNER JOIN dbo.Task t ON te.taskID = t.taskID
                INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID
                WHERE s.projectID = p.projectID AND te.billable = 1
            ), 0) > p.allocatedBudget THEN 'Over Budget'
            WHEN ISNULL((
                SELECT SUM(te.hoursLogged * e.hourlyRate)
                FROM dbo.TimeEntry te
                INNER JOIN dbo.Employee e ON te.employeeID = e.employeeID
                INNER JOIN dbo.Task t ON te.taskID = t.taskID
                INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID
                WHERE s.projectID = p.projectID AND te.billable = 1
            ), 0) > p.allocatedBudget * 0.9 THEN 'Critical (>90%)'
            WHEN ISNULL((
                SELECT SUM(te.hoursLogged * e.hourlyRate)
                FROM dbo.TimeEntry te
                INNER JOIN dbo.Employee e ON te.employeeID = e.employeeID
                INNER JOIN dbo.Task t ON te.taskID = t.taskID
                INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID
                WHERE s.projectID = p.projectID AND te.billable = 1
            ), 0) > p.allocatedBudget * 0.8 THEN 'Warning (>80%)'
            WHEN ISNULL((
                SELECT SUM(te.hoursLogged * e.hourlyRate)
                FROM dbo.TimeEntry te
                INNER JOIN dbo.Employee e ON te.employeeID = e.employeeID
                INNER JOIN dbo.Task t ON te.taskID = t.taskID
                INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID
                WHERE s.projectID = p.projectID AND te.billable = 1
            ), 0) > p.allocatedBudget * 0.7 THEN 'Watch (>70%)'
            ELSE 'Healthy'
        END AS budgetHealth
    FROM dbo.Project p
    WHERE p.projectID = @projectID
);
GO

-- 5. PREPROCESSING: Prepare AI training dataset
CREATE OR ALTER FUNCTION dbo.fn_PrepareAITrainingDataset(@startDate DATE, @endDate DATE)
RETURNS @TrainingData TABLE (
    projectID INT,
    projectCode NVARCHAR(20),
    projectDuration INT,
    teamSize INT,
    totalBudget DECIMAL(15,2),
    riskCount INT,
    avgTaskCompletion DECIMAL(5,2),
    wentOverBudget BIT,
    actualDuration INT,
    costVariance DECIMAL(15,2)
)
WITH SCHEMABINDING
AS
BEGIN
    INSERT INTO @TrainingData
    SELECT 
        p.projectID,
        p.projectCode,
        DATEDIFF(DAY, p.startDate, p.endDate) AS projectDuration,
        (SELECT COUNT(DISTINCT t.assigneeID) 
         FROM dbo.Task t 
         INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID 
         WHERE s.projectID = p.projectID AND t.assigneeID IS NOT NULL) AS teamSize,
        p.allocatedBudget AS totalBudget,
        (SELECT COUNT(*) FROM dbo.Issue i WHERE i.projectID = p.projectID AND i.type = 'Risk') AS riskCount,
        dbo.fn_CalculateProjectCompletion(p.projectID) AS avgTaskCompletion,
        CASE WHEN ISNULL((
            SELECT SUM(te.hoursLogged * e.hourlyRate)
            FROM dbo.TimeEntry te
            INNER JOIN dbo.Employee e ON te.employeeID = e.employeeID
            INNER JOIN dbo.Task t ON te.taskID = t.taskID
            INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID
            WHERE s.projectID = p.projectID AND te.billable = 1
        ), 0) > p.allocatedBudget THEN 1 ELSE 0 END AS wentOverBudget,
        ISNULL((
            SELECT DATEDIFF(DAY, p.startDate, MAX(te.dateWorked))
            FROM dbo.TimeEntry te
            INNER JOIN dbo.Task t ON te.taskID = t.taskID
            INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID
            WHERE s.projectID = p.projectID
        ), DATEDIFF(DAY, p.startDate, p.endDate)) AS actualDuration,
        (ISNULL((
            SELECT SUM(te.hoursLogged * e.hourlyRate)
            FROM dbo.TimeEntry te
            INNER JOIN dbo.Employee e ON te.employeeID = e.employeeID
            INNER JOIN dbo.Task t ON te.taskID = t.taskID
            INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID
            WHERE s.projectID = p.projectID AND te.billable = 1
        ), 0) - p.allocatedBudget) AS costVariance
    FROM dbo.Project p
    WHERE p.status = 'Completed'
      AND p.endDate BETWEEN @startDate AND @endDate;
    
    RETURN;
END;
GO

-- 6. VALIDATION: Check task dependencies before completion
CREATE OR ALTER FUNCTION dbo.fn_CheckTaskDependencies(@taskID INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN (
    SELECT 
        t.taskID,
        t.title,
        COUNT(DISTINCT it.issueID) AS blockingIssuesCount,
        STRING_AGG(i.title, ', ') WITHIN GROUP (ORDER BY i.title) AS blockingIssues,
        CASE 
            WHEN EXISTS (
                SELECT 1 
                FROM dbo.Issue_Task it2 
                INNER JOIN dbo.Issue i2 ON it2.issueID = i2.issueID 
                WHERE it2.taskID = t.taskID 
                  AND i2.status IN ('Open', 'In Progress')
                  AND i2.severity >= 15
            ) THEN 1 
            ELSE 0 
        END AS hasCriticalBlockers
    FROM dbo.Task t
    LEFT JOIN dbo.Issue_Task it ON t.taskID = it.taskID
    LEFT JOIN dbo.Issue i ON it.issueID = i.issueID AND i.status IN ('Open', 'In Progress')
    WHERE t.taskID = @taskID
    GROUP BY t.taskID, t.title
);
GO

-- 7. COMPUTATION: Calculate employee utilization rate (added for completeness)
CREATE OR ALTER FUNCTION dbo.fn_CalculateEmployeeUtilization(@employeeID INT, @startDate DATE, @endDate DATE)
RETURNS DECIMAL(5,2)
WITH SCHEMABINDING
AS
BEGIN
    IF NOT EXISTS (SELECT 1 FROM dbo.Employee WHERE employeeID = @employeeID)
        RETURN 0.00;
    
    DECLARE @totalHours DECIMAL(6,2);
    DECLARE @availableHours DECIMAL(6,2);
    
    -- Total billable hours logged
    SELECT @totalHours = SUM(te.hoursLogged)
    FROM dbo.TimeEntry te
    WHERE te.employeeID = @employeeID
      AND te.dateWorked BETWEEN @startDate AND @endDate
      AND te.billable = 1;
    
    -- Available hours (assuming 40 hours/week, 5 days)
    SET @availableHours = DATEDIFF(WEEK, @startDate, @endDate) * 40.0;
    
    RETURN CASE 
        WHEN @availableHours = 0 THEN 0.00
        ELSE (ISNULL(@totalHours, 0) / @availableHours) * 100
    END;
END;
GO

-- 8. COMPUTATION: Get project risk summary (added for completeness)
CREATE OR ALTER FUNCTION dbo.fn_GetProjectRiskSummary(@projectID INT)
RETURNS TABLE
WITH SCHEMABINDING
AS
RETURN (
    SELECT 
        p.projectID,
        COUNT(i.issueID) AS totalRisks,
        AVG(i.severity) AS avgSeverity,
        SUM(CASE WHEN i.severity >= 15 THEN 1 ELSE 0 END) AS highSeverityCount,
        STRING_AGG(i.title, '; ') WITHIN GROUP (ORDER BY i.severity DESC) AS topRisks
    FROM dbo.Project p
    LEFT JOIN dbo.Issue i ON p.projectID = i.projectID AND i.type = 'Risk'
    WHERE p.projectID = @projectID
    GROUP BY p.projectID
);
GO

PRINT 'All 8 functions created successfully.';
GO 
