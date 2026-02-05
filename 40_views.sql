/*******************************************************************************
  Nancy's PMO Database - Views
  File: 40_views.sql
  Description: Strategic views for business intelligence
*******************************************************************************/
USE NancysPMO;
GO

/*******************************************************************************
  VIEW 1: Project Budget Health Dashboard
  Purpose: Identify projects nearing or exceeding budget
  Note: Assumes actual_cost is added to Project table or calculated elsewhere; removed here as it doesn't exist.
*******************************************************************************/
CREATE OR ALTER VIEW dbo.vw_ProjectBudgetSignals WITH SCHEMABINDING AS
SELECT 
    p.projectID,
    p.projectCode,
    p.name AS project_name,
    p.allocatedBudget,
    -- p.actualCost AS actual_cost,  -- Removed: column doesn't exist; add to table if needed
    p.startDate,
    p.endDate,
    p.status,
    
    -- Key metrics (placeholder for actual_cost; calculate from TimeEntry if added)
    -- (p.allocatedBudget - p.actualCost) AS budget_remaining,
    -- (p.actualCost / NULLIF(p.allocatedBudget, 0)) * 100 AS budget_utilization_percent,
    DATEDIFF(DAY, GETDATE(), p.endDate) AS days_remaining,
    
    -- Risk signals (commented out due to missing actual_cost)
    -- CASE 
    --     WHEN p.actualCost > p.allocatedBudget THEN 'Over Budget'
    --     ... (rest of CASE)
    -- END AS budget_health,
    
    -- Time signals
    CASE 
        WHEN GETDATE() > p.endDate AND p.status != 'Completed' THEN 'Past Deadline'
        WHEN DATEDIFF(DAY, GETDATE(), p.endDate) < 7 THEN 'Deadline < 7 days'
        WHEN DATEDIFF(DAY, GETDATE(), p.endDate) < 30 THEN 'Deadline < 30 days'
        ELSE 'On Track'
    END AS timeline_status,
    
    -- Project Manager info
    e.firstName + ' ' + e.lastName AS project_manager_name,
    e.email AS project_manager_email
    
FROM dbo.Project p
INNER JOIN dbo.Employee e ON p.pmID = e.employeeID
WHERE p.status IN ('Active', 'On-Hold');
GO

/*******************************************************************************
  VIEW 2: Resource Allocation & Overload
  Purpose: Identify over-allocated employees
*******************************************************************************/
CREATE OR ALTER VIEW dbo.vw_EmployeeWorkload WITH SCHEMABINDING AS
WITH EmployeeWeeklyHours AS (
    SELECT 
        te.employeeID,
        DATEPART(YEAR, te.dateWorked) AS work_year,
        DATEPART(WEEK, te.dateWorked) AS work_week,
        SUM(te.hoursLogged) AS total_hours_logged
    FROM dbo.TimeEntry te
    WHERE te.dateWorked >= DATEADD(MONTH, -3, GETDATE())  -- Last 3 months
    GROUP BY te.employeeID, DATEPART(YEAR, te.dateWorked), DATEPART(WEEK, te.dateWorked)
),
CurrentAssignments AS (
    SELECT 
        t.assigneeID AS employeeID,
        COUNT(*) AS active_task_count,
        SUM(t.estimatedHours) AS total_estimated_hours
    FROM dbo.Task t
    INNER JOIN dbo.Sprint s ON t.sprintID = s.sprintID
    INNER JOIN dbo.Project p ON s.projectID = p.projectID
    WHERE t.status NOT IN ('Done', 'Cancelled')
      AND p.status = 'Active'
      AND t.assigneeID IS NOT NULL
    GROUP BY t.assigneeID
)
SELECT 
    e.employeeID,
    e.firstName + ' ' + e.lastName AS employee_name,
    e.email,
    e.role,
    d.name AS department,
    
    -- Current assignments
    COALESCE(ca.active_task_count, 0) AS active_task_count,
    COALESCE(ca.total_estimated_hours, 0) AS pending_hours,
    
    -- Historical workload (avg weekly hours last 3 months)
    COALESCE(AVG(ewh.total_hours_logged), 0) AS avg_weekly_hours_last_3mo,
    COALESCE(MAX(ewh.total_hours_logged), 0) AS max_weekly_hours_last_3mo,
    
    -- Capacity analysis
    e.hourlyRate,
    40 AS weekly_capacity_hours,  -- Standard work week
    
    -- Overload signals
    CASE 
        WHEN COALESCE(AVG(ewh.total_hours_logged), 0) > 45 THEN 'Chronic Overload (>45hrs/wk)'
        WHEN COALESCE(MAX(ewh.total_hours_logged), 0) > 50 THEN 'Peak Overload (>50hrs)'
        WHEN COALESCE(AVG(ewh.total_hours_logged), 0) > 40 THEN 'Consistently Over Capacity'
        WHEN COALESCE(ca.total_estimated_hours, 0) > 80 THEN 'Heavy Backlog (>80hrs)'
        WHEN COALESCE(ca.active_task_count, 0) > 10 THEN 'Task Overload (>10 tasks)'
        ELSE 'Within Capacity'
    END AS workload_status,
    
    -- Recommendation
    CASE 
        WHEN COALESCE(AVG(ewh.total_hours_logged), 0) > 45 OR COALESCE(ca.total_estimated_hours, 0) > 80 THEN 'Reduce Assignment'
        WHEN COALESCE(AVG(ewh.total_hours_logged), 0) < 30 AND COALESCE(ca.total_estimated_hours, 0) < 40 THEN 'Can Take More Work'
        ELSE 'Maintain Current Load'
    END AS allocation_recommendation
    
FROM dbo.Employee e
LEFT JOIN dbo.Department d ON e.departmentID = d.departmentID
LEFT JOIN CurrentAssignments ca ON e.employeeID = ca.employeeID
LEFT JOIN EmployeeWeeklyHours ewh ON e.employeeID = ewh.employeeID
WHERE e.is_active = 1
GROUP BY 
    e.employeeID, e.firstName, e.lastName, e.email, e.role, e.hourlyRate,
    d.name, ca.active_task_count, ca.total_estimated_hours;
GO

/*******************************************************************************
  VIEW 3: Critical Risks & Issues Dashboard
  Purpose: Monitor high-priority risks and issues
*******************************************************************************/
CREATE OR ALTER VIEW dbo.vw_CriticalRisksIssues WITH SCHEMABINDING AS
SELECT 
    i.issueID,
    i.title,
    i.type,
    -- i.priority,  -- Removed: column doesn't exist; use type/severity instead
    i.probability,
    i.impact,
    i.severity,
    i.status,
    i.mitigationPlan,
    i.created_at AS reported_date,
    DATEDIFF(DAY, i.created_at, GETDATE()) AS days_open,
    
    -- Project context
    p.projectID,
    p.projectCode,
    p.name AS project_name,
    p.status AS project_status,
    
    -- People involved
    reporter.firstName + ' ' + reporter.lastName AS reported_by,
    reporter.email AS reporter_email,
    assignee.firstName + ' ' + assignee.lastName AS assigned_to,
    assignee.email AS assignee_email,
    
    -- Impact assessment
    (SELECT COUNT(*) FROM dbo.Issue_Task it WHERE it.issueID = i.issueID) AS blocked_tasks_count,
    
    -- Risk scoring (adjusted for no priority)
    CASE 
        WHEN i.type = 'Risk' AND i.severity >= 20 THEN 'Extreme Risk'
        WHEN i.type = 'Risk' AND i.severity >= 15 THEN 'High Risk'
        WHEN i.type = 'Risk' AND i.severity >= 10 THEN 'Medium Risk'
        WHEN i.type = 'Issue' AND i.severity >= 15 THEN 'Critical Issue'  -- Using severity as proxy
        WHEN i.type = 'Issue' AND i.severity >= 10 THEN 'High Priority Issue'
        ELSE 'Monitor'
    END AS risk_level,
    
    -- Action required
    CASE 
        WHEN i.type = 'Risk' AND i.severity >= 15 AND i.mitigationPlan IS NULL THEN 'URGENT: Needs Mitigation Plan'
        WHEN i.type = 'Issue' AND i.severity >= 15 AND i.status = 'Open' 
             AND DATEDIFF(DAY, i.created_at, GETDATE()) > 3 THEN 'URGENT: Stalled Critical Issue'
        WHEN i.status = 'Open' AND DATEDIFF(DAY, i.created_at, GETDATE()) > 14 THEN 'Review: Long-open Item'
        WHEN i.mitigationPlan IS NOT NULL AND i.status = 'Open' THEN 'Execute Mitigation'
        ELSE 'Monitor'
    END AS required_action,
    
    -- SLA status (adjusted for no priority)
    CASE 
        WHEN i.severity >= 20 AND DATEDIFF(HOUR, i.created_at, GETDATE()) > 24 THEN 'SLA Breached'
        WHEN i.severity >= 15 AND DATEDIFF(HOUR, i.created_at, GETDATE()) > 72 THEN 'SLA Breached'
        ELSE 'Within SLA'
    END AS sla_status

FROM dbo.Issue i
INNER JOIN dbo.Project p ON i.projectID = p.projectID
INNER JOIN dbo.Employee reporter ON i.reportedByEmployeeID = reporter.employeeID
LEFT JOIN dbo.Employee assignee ON i.assignedToEmployeeID = assignee.employeeID
WHERE i.status IN ('Open', 'In Progress')
  AND p.status IN ('Active', 'On-Hold');
  -- ORDER BY removed: Not allowed in views without TOP/OFFSET/FOR XML
GO

/*******************************************************************************
  BONUS VIEW: Sprint Progress & Velocity
  Purpose: Track Agile team performance
*******************************************************************************/
CREATE OR ALTER VIEW dbo.vw_SprintPerformance WITH SCHEMABINDING AS
SELECT 
    s.sprintID,
    s.name AS sprint_name,
    -- s.sprint_number,  -- Removed: column doesn't exist
    s.startDate,
    s.endDate,
    s.goal,
    
    -- Project context
    p.projectID,
    p.projectCode,
    p.name AS project_name,
    
    -- Sprint metrics
    DATEDIFF(DAY, s.startDate, s.endDate) + 1 AS sprint_length_days,
    DATEDIFF(DAY, GETDATE(), s.endDate) AS days_remaining,
    
    -- Task metrics
    COUNT(t.taskID) AS total_tasks,
    SUM(CASE WHEN t.status = 'Done' THEN 1 ELSE 0 END) AS completed_tasks,
    SUM(t.storyPoints) AS total_story_points,
    SUM(CASE WHEN t.status = 'Done' THEN t.storyPoints ELSE 0 END) AS completed_story_points,
    
    -- Effort metrics
    SUM(t.estimatedHours) AS total_estimated_hours,
    SUM(t.actualHours) AS total_actual_hours,  -- Corrected: actualHours
    
    -- Progress calculations
    CASE 
        WHEN COUNT(t.taskID) = 0 THEN 0
        ELSE (SUM(CASE WHEN t.status = 'Done' THEN 1.0 ELSE 0 END) / COUNT(t.taskID)) * 100
    END AS completion_percentage,
    
    -- Velocity
    SUM(CASE WHEN t.status = 'Done' THEN t.storyPoints ELSE 0 END) AS sprint_velocity,
    
    -- Health indicators
    CASE 
        WHEN DATEDIFF(DAY, GETDATE(), s.endDate) < 0 THEN 'Sprint Ended'
        WHEN (SUM(CASE WHEN t.status = 'Done' THEN 1.0 ELSE 0 END) / NULLIF(COUNT(t.taskID), 0)) * 100 >= 100 THEN 'Completed'
        WHEN (SUM(CASE WHEN t.status = 'Done' THEN 1.0 ELSE 0 END) / NULLIF(COUNT(t.taskID), 0)) * 100 >= 
             (DATEDIFF(DAY, s.startDate, GETDATE()) * 100.0 / NULLIF(DATEDIFF(DAY, s.startDate, s.endDate), 0)) THEN 'On Track'
        ELSE 'Behind Schedule'
    END AS sprint_health

FROM dbo.Sprint s
INNER JOIN dbo.Project p ON s.projectID = p.projectID
LEFT JOIN dbo.Task t ON s.sprintID = t.sprintID
WHERE s.is_active = 1 OR s.endDate >= DATEADD(MONTH, -1, GETDATE())  -- Active or recent
GROUP BY 
    s.sprintID, s.name, s.startDate, s.endDate, s.goal,
    p.projectID, p.projectCode, p.name;
GO

PRINT 'All 4 views created successfully.';
GO