/*******************************************************************************
  Nancy's PMO Database - Security Roles (RBAC)
  File: 70_security_roles.sql
  Description: Implements Role-Based Access Control with GRANT/REVOKE permissions.
  Adapted for small company: PMOManager handles finance/resource management.
  Roles: Administrator, domain-specific (PMO roles), restricted (read/report), AI-agent.
*******************************************************************************/
USE NancysPMO;
GO

-- 1. CREATE ROLES
-- Administrator: Full access
CREATE ROLE Administrator;
GO

-- Domain-Specific Roles (mapped to Employee roles)
CREATE ROLE PMOManager;      -- For 'Project Manager' employees (includes finance/resource management)
CREATE ROLE Developer;       -- For 'Developer' employees
CREATE ROLE Designer;        -- For 'Designer' employees
CREATE ROLE QAAnalyst;       -- For 'QA Analyst' employees
CREATE ROLE BusinessAnalyst; -- For 'Business Analyst' employees
GO

-- Restricted Roles for Reading/Reporting
CREATE ROLE ReadOnlyReporter;  -- General read-only access for reports
GO

-- AI-Agent/Service-Account Role
CREATE ROLE AI_Agent;  -- For automated processes (e.g., ML datasets)
GO

-- 2. GRANT PERMISSIONS
-- Administrator: Full access to all objects
GRANT SELECT, INSERT, UPDATE, DELETE ON SCHEMA::dbo TO Administrator;
GRANT EXECUTE ON SCHEMA::dbo TO Administrator;
GRANT ALTER ON SCHEMA::dbo TO Administrator;  -- For schema changes if needed
GO

-- PMOManager: Manage projects, tasks, issues, employees, resources, finance; assign roles; generate reports
-- (Consolidated for small company: PM handles finance/resource management)
GRANT SELECT, INSERT, UPDATE ON dbo.Project TO PMOManager;
GRANT SELECT, INSERT, UPDATE ON dbo.Task TO PMOManager;
GRANT SELECT, INSERT, UPDATE ON dbo.Sprint TO PMOManager;
GRANT SELECT, INSERT, UPDATE ON dbo.Issue TO PMOManager;
GRANT SELECT, INSERT, UPDATE ON dbo.CommunicationLog TO PMOManager;
GRANT SELECT, INSERT, UPDATE ON dbo.Employee TO PMOManager;  -- Manage employees/resources
GRANT SELECT ON dbo.Stakeholder TO PMOManager;
GRANT EXECUTE ON dbo.sp_AssignTaskToEmployee TO PMOManager;
GRANT EXECUTE ON dbo.sp_CompleteTask TO PMOManager;
GRANT EXECUTE ON dbo.sp_GenerateFinancialReport TO PMOManager;  -- Financial reports
GRANT EXECUTE ON dbo.sp_PrepareMLDataset TO PMOManager;
GRANT SELECT ON dbo.vw_ProjectBudgetSignals TO PMOManager;
GRANT SELECT ON dbo.vw_EmployeeWorkload TO PMOManager;  -- Resource/workload management
GRANT SELECT ON dbo.vw_CriticalRisksIssues TO PMOManager;
GRANT SELECT ON dbo.vw_SprintPerformance TO PMOManager;
-- Deny sensitive operations
DENY DELETE ON dbo.Employee TO PMOManager;  -- Can't delete employees
GO

-- Developer: Log time, update tasks, read project data
GRANT SELECT, UPDATE ON dbo.Task TO Developer;  -- Update own tasks
GRANT SELECT ON dbo.Project TO Developer;
GRANT SELECT ON dbo.Sprint TO Developer;
GRANT SELECT ON dbo.Issue TO Developer;
GRANT INSERT, SELECT ON dbo.TimeEntry TO Developer;  -- Log time
GRANT EXECUTE ON dbo.sp_LogWorkTime TO Developer;
GRANT SELECT ON dbo.vw_EmployeeWorkload TO Developer;
-- Limited access: No project creation or issue management
DENY INSERT, UPDATE, DELETE ON dbo.Project TO Developer;
DENY INSERT, UPDATE, DELETE ON dbo.Issue TO Developer;
GO

-- Designer: Similar to Developer, focused on design tasks
GRANT SELECT, UPDATE ON dbo.Task TO Designer;
GRANT SELECT ON dbo.Project TO Designer;
GRANT SELECT ON dbo.Sprint TO Designer;
GRANT INSERT, SELECT ON dbo.TimeEntry TO Designer;
GRANT EXECUTE ON dbo.sp_LogWorkTime TO Designer;
-- No issue or project management
DENY INSERT, UPDATE, DELETE ON dbo.Project TO Designer;
DENY INSERT, UPDATE, DELETE ON dbo.Issue TO Designer;
GO

-- QAAnalyst: Test and update issues, log time
GRANT SELECT, INSERT, UPDATE ON dbo.Issue TO QAAnalyst;  -- Manage issues
GRANT SELECT, UPDATE ON dbo.Task TO QAAnalyst;
GRANT SELECT ON dbo.Project TO QAAnalyst;
GRANT SELECT ON dbo.Sprint TO QAAnalyst;
GRANT INSERT, SELECT ON dbo.TimeEntry TO QAAnalyst;
GRANT EXECUTE ON dbo.sp_LogWorkTime TO QAAnalyst;
GRANT EXECUTE ON dbo.sp_CompleteTask TO QAAnalyst;
-- No project creation
DENY INSERT, UPDATE, DELETE ON dbo.Project TO QAAnalyst;
GO

-- BusinessAnalyst: Read and analyze data, generate reports
GRANT SELECT ON dbo.Project TO BusinessAnalyst;
GRANT SELECT ON dbo.Task TO BusinessAnalyst;
GRANT SELECT ON dbo.Sprint TO BusinessAnalyst;
GRANT SELECT ON dbo.Issue TO BusinessAnalyst;
GRANT SELECT ON dbo.Employee TO BusinessAnalyst;
GRANT SELECT ON dbo.Stakeholder TO BusinessAnalyst;
GRANT EXECUTE ON dbo.sp_GenerateFinancialReport TO BusinessAnalyst;
GRANT SELECT ON dbo.vw_ProjectBudgetSignals TO BusinessAnalyst;
GRANT SELECT ON dbo.vw_CriticalRisksIssues TO BusinessAnalyst;
-- No modifications
DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo TO BusinessAnalyst;
GO

-- ReadOnlyReporter: Read-only access to all views and reports
GRANT SELECT ON dbo.vw_ProjectBudgetSignals TO ReadOnlyReporter;
GRANT SELECT ON dbo.vw_EmployeeWorkload TO ReadOnlyReporter;
GRANT SELECT ON dbo.vw_CriticalRisksIssues TO ReadOnlyReporter;
GRANT SELECT ON dbo.vw_SprintPerformance TO ReadOnlyReporter;
GRANT EXECUTE ON dbo.sp_GenerateFinancialReport TO ReadOnlyReporter;
GRANT EXECUTE ON dbo.sp_PrepareMLDataset TO ReadOnlyReporter;
-- No table access or modifications
DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo TO ReadOnlyReporter;
GO

-- AI_Agent: Limited access for automated processes (e.g., ML)
GRANT SELECT ON dbo.Issue TO AI_Agent;  -- For risk prediction
GRANT SELECT ON dbo.Project TO AI_Agent;
GRANT SELECT ON dbo.Task TO AI_Agent;
GRANT EXECUTE ON dbo.sp_PrepareMLDataset TO AI_Agent;
GRANT SELECT ON dbo.vw_SprintPerformance TO AI_Agent;
-- No modifications or sensitive data
DENY INSERT, UPDATE, DELETE ON SCHEMA::dbo TO AI_Agent;
DENY SELECT ON dbo.Employee TO AI_Agent;  -- No personal info
GO

-- 3. REVOKE EXAMPLES (if needed for overrides)
-- Example: Revoke execute on sensitive procedures for restricted roles
REVOKE EXECUTE ON dbo.sp_ArchiveCompletedProjects FROM ReadOnlyReporter;
GO

-- 4. ASSIGN ROLES TO USERS (Examples - customize based on your users)
-- Note: In a real system, create users and assign based on Employee table.
-- Example: Create a service account for AI
CREATE USER AI_Service WITHOUT LOGIN;
ALTER ROLE AI_Agent ADD MEMBER AI_Service;
GO

-- Example: Assign roles based on Employee data (run after users are created)
-- This is pseudo-code; in practice, loop through Employee table and assign.
-- E.g., For a user 'AliceJohnson' with role 'Project Manager':
-- ALTER ROLE PMOManager ADD MEMBER AliceJohnson;
GO

PRINT 'All RBAC roles created and permissions granted successfully.';
GO 
