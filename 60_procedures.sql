-- File: /sql/60_procedures.sql

/*******************************************************************************
  Nancy's PMO Database - Procedures
*******************************************************************************/
USE NancysPMO;
GO

-- 1. WORKFLOW: Assign task to employee with validation
-- Purpose: Assign task with workload checking
-- Roles: Project Manager, Team Lead
CREATE OR ALTER PROCEDURE dbo.sp_AssignTaskToEmployee
    @taskID INT,
    @employeeID INT,
    @assignedByEmployeeID INT,
    @effectiveDate DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET @effectiveDate = ISNULL(@effectiveDate, CAST(GETDATE() AS DATE));
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- 1) Validate employee exists and is active
        IF NOT EXISTS (SELECT 1 FROM Employee WHERE employeeID = @employeeID AND is_active = 1)
            THROW 50001, 'Employee not found or inactive.', 1;
        
        -- 2) Validate task exists and is not completed
        IF NOT EXISTS (SELECT 1 FROM Task WHERE taskID = @taskID AND status != 'Done')
            THROW 50002, 'Task not found or already completed.', 1;
        
        -- 3) Check employee workload (40-hour weekly limit)
        DECLARE @weekStartDate DATE = DATEADD(DAY, -DATEPART(WEEKDAY, @effectiveDate) + 1, @effectiveDate);
        DECLARE @taskHours DECIMAL(5,2);
        
        SELECT @taskHours = estimatedHours 
        FROM Task 
        WHERE taskID = @taskID;
        
        IF dbo.fn_CheckEmployeeWorkload(@employeeID, @weekStartDate, @taskHours) = 1
            THROW 50003, 'Employee would exceed 40-hour weekly workload limit.', 1;
        
        -- 4) Perform assignment
        UPDATE Task
        SET assigneeID = @employeeID,
            updatedAt = GETDATE()
        WHERE taskID = @taskID;
        
        -- 5) Log the assignment (using PRINT since TaskAssignmentHistory table doesn't exist)
        PRINT 'Task ' + CAST(@taskID AS VARCHAR) + ' assigned to Employee ' + CAST(@employeeID AS VARCHAR) + ' by Employee ' + CAST(@assignedByEmployeeID AS VARCHAR) + ' on ' + CAST(GETDATE() AS VARCHAR);
        
        COMMIT TRANSACTION;
        
        SELECT 'Task assigned successfully' AS Message, @taskID AS TaskID, @employeeID AS AssignedTo;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- 2. WORKFLOW: Complete task with dependency checking
-- Purpose: Complete task while enforcing business rules
-- Roles: Team Member, Project Manager
CREATE OR ALTER PROCEDURE dbo.sp_CompleteTask
    @taskID INT,
    @completedByEmployeeID INT,
    @completionNotes NVARCHAR(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- 1) Validate task exists
        IF NOT EXISTS (SELECT 1 FROM Task WHERE taskID = @taskID)
            THROW 50001, 'Task not found.', 1;
        
        -- 2) Check for critical blockers (Business rule enforcement)
        IF EXISTS (
            SELECT 1 
            FROM dbo.fn_CheckTaskDependencies(@taskID) 
            WHERE hasCriticalBlockers = 1
        )
            THROW 50002, 'Task cannot be completed: blocked by critical issues.', 1;
        
        -- 3) Update task status
        UPDATE Task
        SET status = 'Done',
            completionPercentage = 100,
            updatedAt = GETDATE()
        WHERE taskID = @taskID;
        
        -- 4) Log completion (using PRINT since TaskCompletionLog table doesn't exist)
        PRINT 'Task ' + CAST(@taskID AS VARCHAR) + ' completed by Employee ' + CAST(@completedByEmployeeID AS VARCHAR) + ' on ' + CAST(GETDATE() AS VARCHAR) + '. Notes: ' + ISNULL(@completionNotes, 'None');
        
        -- 5) Update sprint metrics if this completes the sprint
        DECLARE @sprintID INT;
        SELECT @sprintID = sprintID FROM Task WHERE taskID = @taskID;
        
        IF NOT EXISTS (
            SELECT 1 FROM Task 
            WHERE sprintID = @sprintID 
              AND status != 'Done'
              AND type != 'Bug'
        )
        BEGIN
            UPDATE Sprint
            SET is_active = 0
            WHERE sprintID = @sprintID;
        END
        
        COMMIT TRANSACTION;
        
        SELECT 'Task completed successfully' AS Message, @taskID AS TaskID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- 3. REPORTING: Generate project financial report
-- Purpose: Create comprehensive financial report
-- Roles: Finance Department, Project Manager
CREATE OR ALTER PROCEDURE dbo.sp_GenerateFinancialReport
    @projectID INT,
    @reportStartDate DATE = NULL,
    @reportEndDate DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    
    -- Set default date range to project dates
    IF @reportStartDate IS NULL OR @reportEndDate IS NULL
    BEGIN
        SELECT @reportStartDate = startDate, @reportEndDate = endDate
        FROM Project
        WHERE projectID = @projectID;
    END
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- Calculate labor costs and actual cost on-the-fly (since Project.actualCost doesn't exist)
        WITH LaborCosts AS (
            SELECT 
                te.employeeID,
                e.hourlyRate,
                SUM(te.hoursLogged) AS totalHours,
                SUM(te.hoursLogged * e.hourlyRate) AS laborCost
            FROM TimeEntry te
            INNER JOIN Employee e ON te.employeeID = e.employeeID
            INNER JOIN Task t ON te.taskID = t.taskID
            INNER JOIN Sprint s ON t.sprintID = s.sprintID
            WHERE s.projectID = @projectID
              AND te.dateWorked BETWEEN @reportStartDate AND @reportEndDate
            GROUP BY te.employeeID, e.hourlyRate
        ),
        ProjectSummary AS (
            SELECT 
                p.projectID,
                p.projectCode,
                p.name AS projectName,
                p.allocatedBudget,
                ISNULL((SELECT SUM(te.hoursLogged * e.hourlyRate)  -- Calculate actualCost on-the-fly
                        FROM TimeEntry te
                        INNER JOIN Employee e ON te.employeeID = e.employeeID
                        INNER JOIN Task t ON te.taskID = t.taskID
                        INNER JOIN Sprint s ON t.sprintID = s.sprintID
                        WHERE s.projectID = p.projectID), 0) AS actualCost,
                (SELECT SUM(laborCost) FROM LaborCosts) AS totalLaborCost,
                COUNT(DISTINCT t.taskID) AS totalTasks,
                COUNT(DISTINCT s.sprintID) AS totalSprints,
                AVG(t.completionPercentage) AS avgCompletion
            FROM Project p
            LEFT JOIN Sprint s ON p.projectID = s.projectID
            LEFT JOIN Task t ON s.sprintID = t.sprintID
            WHERE p.projectID = @projectID
            GROUP BY p.projectID, p.projectCode, p.name, p.allocatedBudget
        )
        SELECT 
            *,
            allocatedBudget - actualCost AS budgetRemaining,
            (actualCost / NULLIF(allocatedBudget, 0)) * 100 AS budgetUtilizationPercent,
            CASE 
                WHEN actualCost > allocatedBudget THEN 'OVER BUDGET'
                WHEN (actualCost / NULLIF(allocatedBudget, 0)) * 100 > 90 THEN 'CRITICAL'
                WHEN (actualCost / NULLIF(allocatedBudget, 0)) * 100 > 80 THEN 'WARNING'
                ELSE 'HEALTHY'
            END AS budgetStatus
        FROM ProjectSummary;
        
        -- Detailed labor breakdown (repeat LaborCosts CTE for scope)
        WITH LaborCosts AS (
            SELECT 
                te.employeeID,
                e.hourlyRate,
                SUM(te.hoursLogged) AS totalHours,
                SUM(te.hoursLogged * e.hourlyRate) AS laborCost
            FROM TimeEntry te
            INNER JOIN Employee e ON te.employeeID = e.employeeID
            INNER JOIN Task t ON te.taskID = t.taskID
            INNER JOIN Sprint s ON t.sprintID = s.sprintID
            WHERE s.projectID = @projectID
              AND te.dateWorked BETWEEN @reportStartDate AND @reportEndDate
            GROUP BY te.employeeID, e.hourlyRate
        )
        SELECT 
            e.firstName + ' ' + e.lastName AS employeeName,
            e.role,
            lc.totalHours,
            e.hourlyRate,
            lc.laborCost,
            (lc.laborCost / NULLIF((SELECT SUM(laborCost) FROM LaborCosts), 0)) * 100 AS percentageOfTotal
        FROM LaborCosts lc
        INNER JOIN Employee e ON lc.employeeID = e.employeeID
        ORDER BY lc.laborCost DESC;
        
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- 4. BATCH OPERATION: Archive completed projects
-- Purpose: Move completed projects to archive tables
-- Roles: Administrator
CREATE OR ALTER PROCEDURE dbo.sp_ArchiveCompletedProjects
    @olderThanMonths INT = 6,
    @dryRun BIT = 1  -- 1 = show what would be archived, 0 = actually archive
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- Identify projects to archive
        DECLARE @ProjectsToArchive TABLE (projectID INT, projectCode NVARCHAR(20));
        
        INSERT INTO @ProjectsToArchive
        SELECT projectID, projectCode
        FROM Project
        WHERE status = 'Completed'
          AND updated_at < DATEADD(MONTH, -@olderThanMonths, GETDATE());
        
        IF @dryRun = 1
        BEGIN
            -- Show what would be archived
            SELECT 
                'DRY RUN - Would archive:' AS Action,
                COUNT(*) AS ProjectCount,
                STRING_AGG(projectCode, ', ') AS Projects
            FROM @ProjectsToArchive;
            
            SELECT * FROM @ProjectsToArchive;
        END
        ELSE
        BEGIN
            -- Get the count for use in PRINT and SELECT
            DECLARE @count INT = (SELECT COUNT(*) FROM @ProjectsToArchive);
            
            -- Actually archive (in real implementation, copy to archive tables)
            PRINT 'Archiving ' + CAST(@count AS VARCHAR) + ' projects...';
            
            -- For now, just mark as archived (no archive tables exist, so soft-delete via status)
            UPDATE Project
            SET status = 'Archived',
                updated_at = GETDATE()
            WHERE projectID IN (SELECT projectID FROM @ProjectsToArchive);
            
            SELECT 'Archived ' + CAST(@count AS VARCHAR) + ' projects' AS Result;
        END
        
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- 5. WORKFLOW: Log time with validation
-- Purpose: Log work hours with business rule enforcement
-- Roles: Team Member
CREATE OR ALTER PROCEDURE dbo.sp_LogWorkTime
    @employeeID INT,
    @taskID INT,
    @dateWorked DATE,
    @hoursLogged DECIMAL(4,2),
    @description NVARCHAR(MAX) = NULL,
    @billable BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        -- 1) Validate employee is assigned to task
        IF NOT EXISTS (
            SELECT 1 
            FROM Task 
            WHERE taskID = @taskID 
              AND (assigneeID = @employeeID OR @employeeID IN (
                  SELECT employeeID FROM Employee WHERE role = 'Project Manager'
              ))
        )
            THROW 50001, 'Employee is not assigned to this task.', 1;
        
        -- 2) Check 24-hour daily limit (Business rule)
        DECLARE @dailyTotal DECIMAL(6,2);
        
        SELECT @dailyTotal = SUM(hoursLogged)
        FROM TimeEntry
        WHERE employeeID = @employeeID
          AND dateWorked = @dateWorked;
        
        SET @dailyTotal = ISNULL(@dailyTotal, 0) + @hoursLogged;
        
        IF @dailyTotal > 24
            THROW 50002, 'Cannot log time: would exceed 24-hour daily limit.', 1;
        
        -- 3) Check 10-hour warning (soft constraint) - Log via PRINT since SystemNotifications table doesn't exist
        IF @dailyTotal > 10
        BEGIN
            PRINT 'Warning: Employee ' + CAST(@employeeID AS VARCHAR) + ' logged ' + CAST(@dailyTotal AS VARCHAR) + ' hours on ' + CAST(@dateWorked AS VARCHAR) + '. Consider reviewing workload.';
        END
        
        -- 4) Insert time entry
        INSERT INTO TimeEntry (dateWorked, hoursLogged, description, taskID, employeeID, billable)
        VALUES (@dateWorked, @hoursLogged, @description, @taskID, @employeeID, @billable);
        
        -- 5) Update task actual hours
        UPDATE Task
        SET actualHours = actualHours + @hoursLogged,
            updatedAt = GETDATE()
        WHERE taskID = @taskID;
        
        -- Note: Removed update to Project.actualCost since the column doesn't exist. Actual cost can be calculated via reports/views.
        
        COMMIT TRANSACTION;
        
        SELECT 'Time logged successfully' AS Message, SCOPE_IDENTITY() AS TimeEntryID;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

-- 6. AI DATASET: Prepare data for machine learning
-- Purpose: Extract and format data for AI/ML training
-- Roles: Data Scientist, System Administrator
CREATE OR ALTER PROCEDURE dbo.sp_PrepareMLDataset
    @datasetType NVARCHAR(50) = 'BudgetPrediction',  -- 'RiskPrediction', 'DurationEstimation'
    @outputFormat NVARCHAR(20) = 'JSON'  -- 'JSON', 'CSV'
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        BEGIN TRANSACTION;
        
        IF @datasetType = 'BudgetPrediction'
        BEGIN
            -- Prepare dataset for budget overrun prediction
            WITH ProjectFeatures AS (
                SELECT 
                    p.projectID,
                    p.allocatedBudget,
                    DATEDIFF(DAY, p.startDate, p.endDate) AS plannedDuration,
                    (SELECT COUNT(DISTINCT e.employeeID) 
                     FROM Employee e
                     INNER JOIN Task t ON e.employeeID = t.assigneeID
                     INNER JOIN Sprint s ON t.sprintID = s.sprintID
                     WHERE s.projectID = p.projectID) AS teamSize,
                    (SELECT COUNT(*) FROM Issue i WHERE i.projectID = p.projectID) AS issueCount,
                    (SELECT AVG(t.completionPercentage) 
                     FROM Task t 
                     INNER JOIN Sprint s ON t.sprintID = s.sprintID 
                     WHERE s.projectID = p.projectID) AS avgCompletion,
                    ISNULL((SELECT SUM(te.hoursLogged * e.hourlyRate)  -- Calculate actualCost on-the-fly
                            FROM TimeEntry te
                            INNER JOIN Employee e ON te.employeeID = e.employeeID
                            INNER JOIN Task t ON te.taskID = t.taskID
                            INNER JOIN Sprint s ON t.sprintID = s.sprintID
                            WHERE s.projectID = p.projectID), 0) AS actualCost,
                    CASE 
                        WHEN ISNULL((SELECT SUM(te.hoursLogged * e.hourlyRate)
                                     FROM TimeEntry te
                                     INNER JOIN Employee e ON te.employeeID = e.employeeID
                                     INNER JOIN Task t ON te.taskID = t.taskID
                                     INNER JOIN Sprint s ON t.sprintID = s.sprintID
                                     WHERE s.projectID = p.projectID), 0) > p.allocatedBudget * 1.1 THEN 2  -- Significantly over
                        WHEN ISNULL((SELECT SUM(te.hoursLogged * e.hourlyRate)
                                     FROM TimeEntry te
                                     INNER JOIN Employee e ON te.employeeID = e.employeeID
                                     INNER JOIN Task t ON te.taskID = t.taskID
                                     INNER JOIN Sprint s ON t.sprintID = s.sprintID
                                     WHERE s.projectID = p.projectID), 0) > p.allocatedBudget THEN 1        -- Slightly over
                        ELSE 0                                              -- On or under budget
                    END AS budgetOutcome
                FROM Project p
                WHERE p.status = 'Completed'
            )
            SELECT 
                projectID,
                allocatedBudget,
                plannedDuration,
                teamSize,
                issueCount,
                avgCompletion,
                budgetOutcome
            FROM ProjectFeatures
            ORDER BY projectID;
        END
        ELSE IF @datasetType = 'RiskPrediction'
        BEGIN
            -- Prepare dataset for risk severity prediction
            SELECT 
                i.issueID,
                i.type,
                i.probability,
                i.impact,
                i.severity,
                LEN(i.description) AS descriptionLength,
                LEN(i.mitigationPlan) AS mitigationPlanLength,
                DATEDIFF(DAY, i.created_at, i.updated_at) AS timeToResolve,
                (SELECT COUNT(*) FROM Issue_Task it WHERE it.issueID = i.issueID) AS affectedTasks,
                CASE 
                    WHEN i.severity >= 15 THEN 'High'
                    WHEN i.severity >= 10 THEN 'Medium'
                    ELSE 'Low'
                END AS riskLevel
            FROM Issue i
            WHERE i.status = 'Closed';
        END
        ELSE
        BEGIN
            -- Default or unsupported type
            SELECT 'Unsupported dataset type: ' + @datasetType AS Message;
        END
        
        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

PRINT 'All 6 procedures have been created';
GO 
