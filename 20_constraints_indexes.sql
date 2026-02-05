/*******************************************************************************
  Nancy's PMO Database - Constraints and Indexes
  File: 20_constraints_indexes.sql
  Description: Adds indexes for performance and any additional constraints
*******************************************************************************/
USE NancysPMO;
GO

-- DEPARTMENT: Index on name for searches
CREATE NONCLUSTERED INDEX IX_Department_Name ON Department (name);

-- EMPLOYEE: Indexes on FKs and searchable fields
CREATE NONCLUSTERED INDEX IX_Employee_DepartmentID ON Employee (departmentID);
CREATE NONCLUSTERED INDEX IX_Employee_Email ON Employee (email);  -- For login/auth
CREATE NONCLUSTERED INDEX IX_Employee_Role ON Employee (role);
CREATE NONCLUSTERED INDEX IX_Employee_EmployeeType ON Employee (employeeType);  -- For access control

-- STAKEHOLDER: Index on email and type for queries
CREATE NONCLUSTERED INDEX IX_Stakeholder_Email ON Stakeholder (email);
CREATE NONCLUSTERED INDEX IX_Stakeholder_Type ON Stakeholder (type);

-- PROJECT: Indexes on FK, status, and dates (already has UNIQUE on projectCode)
CREATE NONCLUSTERED INDEX IX_Project_PmID ON Project (pmID);
CREATE NONCLUSTERED INDEX IX_Project_Status ON Project (status);
CREATE NONCLUSTERED INDEX IX_Project_StartDate ON Project (startDate);
CREATE NONCLUSTERED INDEX IX_Project_EndDate ON Project (endDate);

-- PROJECT_PHASE: Index on FK and sequence
CREATE NONCLUSTERED INDEX IX_ProjectPhase_ProjectID ON ProjectPhase (projectID);
CREATE NONCLUSTERED INDEX IX_ProjectPhase_SequenceOrder ON ProjectPhase (sequenceOrder);

-- SPRINT: Indexes on FKs and dates
CREATE NONCLUSTERED INDEX IX_Sprint_ProjectID ON Sprint (projectID);
CREATE NONCLUSTERED INDEX IX_Sprint_PhaseID ON Sprint (phaseID);
CREATE NONCLUSTERED INDEX IX_Sprint_StartDate ON Sprint (startDate);
CREATE NONCLUSTERED INDEX IX_Sprint_EndDate ON Sprint (endDate);
CREATE NONCLUSTERED INDEX IX_Sprint_IsActive ON Sprint (is_active);

-- TASK: Indexes on FKs and status/type
CREATE NONCLUSTERED INDEX IX_Task_SprintID ON Task (sprintID);
CREATE NONCLUSTERED INDEX IX_Task_AssigneeID ON Task (assigneeID);
CREATE NONCLUSTERED INDEX IX_Task_Status ON Task (status);
CREATE NONCLUSTERED INDEX IX_Task_Type ON Task (type);
CREATE NONCLUSTERED INDEX IX_Task_ParentTaskID ON Task (parentTaskID);

-- TIME_ENTRY: Indexes on FKs and date (for reporting)
CREATE NONCLUSTERED INDEX IX_TimeEntry_TaskID ON TimeEntry (taskID);
CREATE NONCLUSTERED INDEX IX_TimeEntry_EmployeeID ON TimeEntry (employeeID);
CREATE NONCLUSTERED INDEX IX_TimeEntry_DateWorked ON TimeEntry (dateWorked);

-- ISSUE: Indexes on FKs, type, status, and severity
CREATE NONCLUSTERED INDEX IX_Issue_ProjectID ON Issue (projectID);
CREATE NONCLUSTERED INDEX IX_Issue_ReportedByEmployeeID ON Issue (reportedByEmployeeID);
CREATE NONCLUSTERED INDEX IX_Issue_AssignedToEmployeeID ON Issue (assignedToEmployeeID);
CREATE NONCLUSTERED INDEX IX_Issue_Type ON Issue (type);
CREATE NONCLUSTERED INDEX IX_Issue_Status ON Issue (status);
CREATE NONCLUSTERED INDEX IX_Issue_Severity ON Issue (severity);

-- COMMUNICATION_LOG: Indexes on FKs and date/type
CREATE NONCLUSTERED INDEX IX_CommunicationLog_ProjectID ON CommunicationLog (projectID);
CREATE NONCLUSTERED INDEX IX_CommunicationLog_EmployeeID ON CommunicationLog (employeeID);
CREATE NONCLUSTERED INDEX IX_CommunicationLog_StakeholderID ON CommunicationLog (stakeholderID);
CREATE NONCLUSTERED INDEX IX_CommunicationLog_CommunicationDate ON CommunicationLog (communicationDate);
CREATE NONCLUSTERED INDEX IX_CommunicationLog_CommunicationType ON CommunicationLog (communicationType);

-- ISSUE_TASK: Indexes on FKs (junction table)
CREATE NONCLUSTERED INDEX IX_Issue_Task_IssueID ON Issue_Task (issueID);
CREATE NONCLUSTERED INDEX IX_Issue_Task_TaskID ON Issue_Task (taskID);

-- PROJECT_STAKEHOLDER: Indexes on FKs (junction table)
CREATE NONCLUSTERED INDEX IX_Project_Stakeholder_ProjectID ON Project_Stakeholder (projectID);
CREATE NONCLUSTERED INDEX IX_Project_Stakeholder_StakeholderID ON Project_Stakeholder (stakeholderID);

PRINT 'All indexes added successfully.';
GO