/*******************************************************************************
Nancy's PMO Database - Tables Creation
File: 10_tables.sql
*******************************************************************************/

USE master;
GO

IF NOT EXISTS (SELECT name FROM sys.databases WHERE name = 'NancysPMO')
BEGIN
    CREATE DATABASE NancysPMO;
END
GO

USE NancysPMO;
GO

-- 1. DEPARTMENT
CREATE TABLE Department (
    departmentID INT IDENTITY(1,1) PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE,
    description NVARCHAR(MAX) NULL,
    created_at DATETIME2 DEFAULT GETDATE(),
    updated_at DATETIME2 DEFAULT GETDATE()
);
GO

-- 2. EMPLOYEE
CREATE TABLE Employee (
    employeeID INT IDENTITY(1,1) PRIMARY KEY,
    firstName NVARCHAR(50) NOT NULL,
    lastName NVARCHAR(50) NOT NULL,
    email NVARCHAR(100) NOT NULL UNIQUE,
    role NVARCHAR(50) NOT NULL CHECK (role IN ('Developer', 'Designer', 'Project Manager', 'QA Analyst', 'Business Analyst', 'Resource Manager')),
    hourlyRate DECIMAL(10,2) NOT NULL DEFAULT 0.00 CHECK (hourlyRate >= 0),
    hireDate DATE NOT NULL,
    departmentID INT NULL FOREIGN KEY REFERENCES Department(departmentID),
    is_active BIT NOT NULL DEFAULT 1,
    -- Discriminator for employee type (for access control: Regular or Project Manager)
    employeeType NVARCHAR(20) DEFAULT 'Regular' CHECK (employeeType IN ('Regular', 'Project Manager')),
    -- JSON metadata for AI/ML
    skills_json NVARCHAR(MAX) NULL,
    performance_metrics NVARCHAR(MAX) NULL,
    created_at DATETIME2 DEFAULT GETDATE(),
    updated_at DATETIME2 DEFAULT GETDATE()
);
GO

-- 3. STAKEHOLDER
CREATE TABLE Stakeholder (
    stakeholderID INT IDENTITY(1,1) PRIMARY KEY,
    firstName NVARCHAR(50) NOT NULL,
    lastName NVARCHAR(50) NOT NULL,
    email NVARCHAR(100) NOT NULL UNIQUE,
    company NVARCHAR(100) NULL,
    type NVARCHAR(25) NOT NULL CHECK (type IN ('Client', 'Internal Executive')),
    phone NVARCHAR(20) NULL,
    created_at DATETIME2 DEFAULT GETDATE()
);
GO

-- 4. PROJECT
CREATE TABLE Project (
    projectID INT IDENTITY(1,1) PRIMARY KEY,
    projectCode NVARCHAR(20) NOT NULL UNIQUE,  -- Business rule: unique project code
    name NVARCHAR(100) NOT NULL,
    description NVARCHAR(MAX) NULL,
    startDate DATE NOT NULL,
    endDate DATE NOT NULL,
    allocatedBudget DECIMAL(15,2) NOT NULL CHECK (allocatedBudget > 1000),  -- Business rule: > $1000
    status NVARCHAR(15) NOT NULL DEFAULT 'Planned' 
        CHECK (status IN ('Planned', 'Active', 'On-Hold', 'Completed', 'Cancelled')),
    pmID INT NOT NULL FOREIGN KEY REFERENCES Employee(employeeID),
    -- JSON metadata for AI
    metadata_json NVARCHAR(MAX) NULL,
    ai_tags NVARCHAR(MAX) NULL,
    created_at DATETIME2 DEFAULT GETDATE(),
    updated_at DATETIME2 DEFAULT GETDATE(),
    
    -- Business rule: end date after start date
    CONSTRAINT CHK_Project_Dates CHECK (endDate > startDate)
);
GO

-- 5. PROJECT_PHASE
CREATE TABLE ProjectPhase (
    phaseID INT IDENTITY(1,1) PRIMARY KEY,
    name NVARCHAR(50) NOT NULL,
    description NVARCHAR(MAX) NULL,
    sequenceOrder INT NOT NULL CHECK (sequenceOrder > 0),
    projectID INT NOT NULL FOREIGN KEY REFERENCES Project(projectID) ON DELETE CASCADE,
    created_at DATETIME2 DEFAULT GETDATE(),
    updated_at DATETIME2 DEFAULT GETDATE(),
    
    -- Business rule: unique sequence per project
    CONSTRAINT UQ_Phase_Sequence UNIQUE (projectID, sequenceOrder)
);
GO

-- 6. SPRINT
CREATE TABLE Sprint (
    sprintID INT IDENTITY(1,1) PRIMARY KEY,
    name NVARCHAR(50) NOT NULL,
    goal NVARCHAR(MAX) NULL,
    startDate DATE NOT NULL,
    endDate DATE NOT NULL,
    projectID INT NOT NULL FOREIGN KEY REFERENCES Project(projectID) ON DELETE CASCADE,
    phaseID INT NOT NULL FOREIGN KEY REFERENCES ProjectPhase(phaseID),  -- Now mandatory (NOT NULL)
    is_active BIT DEFAULT 0,
    created_at DATETIME2 DEFAULT GETDATE(),
    
    -- Business rules
    CONSTRAINT CHK_Sprint_Dates CHECK (endDate > startDate),
    CONSTRAINT CHK_Sprint_Duration CHECK (DATEDIFF(DAY, startDate, endDate) <= 28),  -- Max 4 weeks
    CONSTRAINT UQ_Sprint_Project UNIQUE (projectID, name)
);
GO

-- 7. TASK
CREATE TABLE Task (
    taskID INT IDENTITY(1,1) PRIMARY KEY,
    title NVARCHAR(100) NOT NULL,
    description NVARCHAR(MAX) NULL,
    storyPoints INT NULL CHECK (storyPoints >= 0),
    estimatedHours DECIMAL(5,2) NULL CHECK (estimatedHours > 0),  -- Business rule: > 0
    actualHours DECIMAL(5,2) DEFAULT 0.00 CHECK (actualHours >= 0),  -- Business rule: >= 0
    status NVARCHAR(20) NOT NULL DEFAULT 'To Do'
        CHECK (status IN ('To Do', 'In Progress', 'In Review', 'Done', 'Blocked')),
    type NVARCHAR(20) NOT NULL DEFAULT 'Task'
        CHECK (type IN ('Feature', 'Bug', 'Task', 'Improvement')),
    createdAt DATETIME2 DEFAULT GETDATE(),
    updatedAt DATETIME2 DEFAULT GETDATE(),
    sprintID INT NOT NULL FOREIGN KEY REFERENCES Sprint(sprintID) ON DELETE CASCADE,
    assigneeID INT NULL FOREIGN KEY REFERENCES Employee(employeeID),
    parentTaskID INT NULL FOREIGN KEY REFERENCES Task(taskID),
    
    -- Business rule: completion percentage
    completionPercentage DECIMAL(5,2) DEFAULT 0.00 CHECK (completionPercentage BETWEEN 0 AND 100)
);
GO

-- 8. TIME_ENTRY
CREATE TABLE TimeEntry (
    entryID INT IDENTITY(1,1) PRIMARY KEY,
    dateWorked DATE NOT NULL,
    hoursLogged DECIMAL(4,2) NOT NULL CHECK (hoursLogged > 0 AND hoursLogged <= 24),  -- Business rule
    description NVARCHAR(MAX) NULL,
    taskID INT NOT NULL FOREIGN KEY REFERENCES Task(taskID) ON DELETE CASCADE,
    employeeID INT NOT NULL FOREIGN KEY REFERENCES Employee(employeeID),
    billable BIT NOT NULL DEFAULT 1,
    created_at DATETIME2 DEFAULT GETDATE(),
    updated_at DATETIME2 DEFAULT GETDATE(),
    
    -- Business rule: no duplicate time logs for same task/employee/day
    CONSTRAINT UQ_TimeEntry_Unique UNIQUE (taskID, employeeID, dateWorked),
    
    -- Business rule: cannot log time for future dates
    CONSTRAINT CHK_TimeEntry_Date CHECK (dateWorked <= CAST(GETDATE() AS DATE))
);
GO

-- 9. ISSUE (Risk Matrix)
CREATE TABLE Issue (
    issueID INT IDENTITY(1,1) PRIMARY KEY,
    title NVARCHAR(200) NOT NULL,
    description NVARCHAR(MAX) NULL,
    type NVARCHAR(20) NOT NULL CHECK (type IN ('Risk', 'Issue')),
    probability INT NULL CHECK (probability BETWEEN 1 AND 5),  -- 1-5 scale
    impact INT NULL CHECK (impact BETWEEN 1 AND 5),           -- 1-5 scale
    severity AS (probability * impact) PERSISTED,  -- Computed column
    mitigationPlan NVARCHAR(MAX) NULL,
    status NVARCHAR(20) NOT NULL DEFAULT 'Open'
        CHECK (status IN ('Open', 'In Progress', 'Mitigated', 'Resolved', 'Closed')),
    projectID INT NOT NULL FOREIGN KEY REFERENCES Project(projectID) ON DELETE CASCADE,
    reportedByEmployeeID INT NOT NULL FOREIGN KEY REFERENCES Employee(employeeID),
    assignedToEmployeeID INT NULL FOREIGN KEY REFERENCES Employee(employeeID),
    created_at DATETIME2 DEFAULT GETDATE(),
    updated_at DATETIME2 DEFAULT GETDATE(),
    
    -- JSON for AI/ML analysis
    riskFactors_json NVARCHAR(MAX) NULL,
    
    -- Business rule: Risks must have probability/impact
    CONSTRAINT CHK_Issue_Risk_Fields CHECK (
        (type = 'Risk' AND probability IS NOT NULL AND impact IS NOT NULL) OR
        (type = 'Issue' AND (probability IS NULL OR impact IS NULL))
    )
);
GO

-- 10. COMMUNICATION_LOG
CREATE TABLE CommunicationLog (
    logID INT IDENTITY(1,1) PRIMARY KEY,
    communicationDate DATETIME2 NOT NULL DEFAULT GETDATE(),
    subject NVARCHAR(200) NOT NULL,
    summary NVARCHAR(MAX) NULL,
    projectID INT NOT NULL FOREIGN KEY REFERENCES Project(projectID) ON DELETE CASCADE,
    employeeID INT NOT NULL FOREIGN KEY REFERENCES Employee(employeeID),
    stakeholderID INT NULL FOREIGN KEY REFERENCES Stakeholder(stakeholderID),
    communicationType NVARCHAR(30) DEFAULT 'Meeting'
        CHECK (communicationType IN ('Meeting', 'Email', 'Phone Call', 'Presentation')),
    created_at DATETIME2 DEFAULT GETDATE(),
    
    -- JSON for AI sentiment analysis
    sentiment_metadata NVARCHAR(MAX) NULL
);
GO

-- 11. ISSUE_TASK (Many-to-Many Junction)
CREATE TABLE Issue_Task (
    issueID INT NOT NULL FOREIGN KEY REFERENCES Issue(issueID) ON DELETE NO ACTION,
    taskID INT NOT NULL FOREIGN KEY REFERENCES Task(taskID) ON DELETE NO ACTION,
    relationshipType NVARCHAR(20) DEFAULT 'Blocks' 
        CHECK (relationshipType IN ('Blocks', 'Related To', 'Caused By')),
    created_at DATETIME2 DEFAULT GETDATE(),
    
    PRIMARY KEY (issueID, taskID)
);
GO

-- 12. PROJECT_STAKEHOLDER (Many-to-Many Junction)
CREATE TABLE Project_Stakeholder (
    projectID INT NOT NULL FOREIGN KEY REFERENCES Project(projectID) ON DELETE CASCADE,
    stakeholderID INT NOT NULL FOREIGN KEY REFERENCES Stakeholder(stakeholderID),
    roleInProject NVARCHAR(50) NULL,
    isPrimary BIT NOT NULL DEFAULT 0,  -- Business rule: at least one primary stakeholder
    notificationPreference NVARCHAR(20) DEFAULT 'Email'
        CHECK (notificationPreference IN ('Email', 'Dashboard', 'Both', 'None')),
    created_at DATETIME2 DEFAULT GETDATE(),
    
    PRIMARY KEY (projectID, stakeholderID)
);
GO

PRINT 'All 12 tables created successfully with constraints.';
GO