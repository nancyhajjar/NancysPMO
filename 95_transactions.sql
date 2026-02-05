USE NancysPMO;
GO

CREATE OR ALTER PROCEDURE dbo.sp_Transactional_TaskAssignment
    @taskID INT,
    @employeeID INT,
    @hours DECIMAL(4,2)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- Consistency check 1: task exists and not done
        IF NOT EXISTS (
            SELECT 1 FROM Task
            WHERE taskID = @taskID AND status <> 'Done'
        )
            THROW 60001, 'Invalid task state.', 1;

        -- Consistency check 2: employee active
        IF NOT EXISTS (
            SELECT 1 FROM Employee
            WHERE employeeID = @employeeID AND is_active = 1
        )
            THROW 60002, 'Inactive employee.', 1;

        -- Step 1: assign task
        UPDATE Task
        SET assigneeID = @employeeID,
            updatedAt = GETDATE()
        WHERE taskID = @taskID;

        -- Step 2: log time
        INSERT INTO TimeEntry (employeeID, taskID, dateWorked, hoursLogged)
        VALUES (@employeeID, @taskID, CAST(GETDATE() AS DATE), @hours);

        -- Business rule: max 12h per day
        IF @hours > 12
            THROW 60003, 'Exceeded allowed daily hours.', 1;

        COMMIT TRANSACTION;
        SELECT 'Transaction committed successfully' AS Result;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SELECT
            'Transaction rolled back' AS Result,
            ERROR_MESSAGE() AS ErrorMessage;
    END CATCH
END;
GO


CREATE OR ALTER PROCEDURE dbo.sp_Transactional_ProjectBudgetUpdate
    @projectID INT,
    @newBudget DECIMAL(12,2)
AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @currentBudget DECIMAL(12,2);

        SELECT @currentBudget = allocatedBudget
        FROM Project
        WHERE projectID = @projectID;

        IF @currentBudget IS NULL
            THROW 61001, 'Project not found.', 1;

        -- Consistency rule: budget cannot decrease by more than 20%
        IF @newBudget < @currentBudget * 0.8
            THROW 61002, 'Budget reduction exceeds allowed limit.', 1;

        UPDATE Project
        SET allocatedBudget = @newBudget,
            updated_at = GETDATE()
        WHERE projectID = @projectID;

        -- Audit trigger fires here automatically

        COMMIT TRANSACTION;
        SELECT 'Budget update committed' AS Result;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        SELECT
            'Budget update rolled back' AS Result,
            ERROR_MESSAGE() AS ErrorMessage;
    END CATCH
END;
GO

