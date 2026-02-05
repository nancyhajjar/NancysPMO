USE NancysPMO;
GO

-- Trigger 1
CREATE OR ALTER TRIGGER dbo.tr_Project_Audit
ON dbo.Project
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    -- Status change
    INSERT INTO dbo.AuditLog (tableName, recordID, columnName, oldValue, newValue)
    SELECT
        'Project',
        i.projectID,
        'status',
        d.status,
        i.status
    FROM inserted i
    JOIN deleted d ON i.projectID = d.projectID
    WHERE ISNULL(i.status, '') <> ISNULL(d.status, '');

    -- Budget change
    INSERT INTO dbo.AuditLog (tableName, recordID, columnName, oldValue, newValue)
    SELECT
        'Project',
        i.projectID,
        'allocatedBudget',
        CAST(d.allocatedBudget AS NVARCHAR),
        CAST(i.allocatedBudget AS NVARCHAR)
    FROM inserted i
    JOIN deleted d ON i.projectID = d.projectID
    WHERE i.allocatedBudget <> d.allocatedBudget;
END;
GO

-- Trigger 2 
CREATE OR ALTER TRIGGER dbo.tr_Task_UpdateTimestamp
ON dbo.Task
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE t
    SET updatedAt = GETDATE()
    FROM dbo.Task t
    JOIN inserted i ON t.taskID = i.taskID;
END;
GO

-- Trigger 3 
CREATE OR ALTER TRIGGER dbo.tr_Task_CompletionRule
ON dbo.Task
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted
        WHERE status = 'Done'
          AND completionPercentage < 100
    )
    BEGIN
        RAISERROR ('Completed tasks must have 100%% completion.', 16, 1);
        ROLLBACK TRANSACTION;
    END
END;
GO

