# NancysPMO
# nancy-pmo-database

## Project Overview

**NancysPMO** is a relational database system built using **Microsoft SQL Server** to support the operations of a **Project Management Office (PMO)**.

The project focuses on enforcing **data integrity**, **business rules**, **auditing**, and **transactional consistency** directly at the database level using:
- Triggers
- Stored procedures
- Transactions
- Audit logging
- Error handling

This project was developed as part of a **university database course** and follows strict academic requirements.

---

## Objectives

The main objectives of this project are:

- Design a normalized relational database for PMO operations
- Enforce business logic at the database layer
- Track critical changes using an audit system
- Demonstrate ACID-compliant transactions
- Provide clear testing and validation scripts
- Prepare the system for future frontend, NoSQL, and AI integration

---

## Technologies Used

- Microsoft SQL Server
- Transact-SQL (T-SQL)
- SQL Server Management Studio (SSMS)

---

## Database Schema

The database consists of the following core tables:

### Employee
Stores employee information and activity status.

### Project
Stores project metadata including:
- Status
- Allocated budget
- Ownership
- Creation and update tracking

### Task
Represents tasks under projects with enforced status and completion rules.

### TimeEntry
Stores logged working hours per employee and task.

### AuditLog
Append-only table used to track critical changes.

---

## Audit System

### Audit Columns
All main tables include:
- `createdAt`
- `createdBy`
- `updatedAt`
- `updatedBy`

These fields are automatically maintained using triggers.

### Audit Log Table

The `AuditLog` table records:
- Table name
- Record ID
- Column name
- Old value
- New value
- User who made the change
- Timestamp of change

Only **critical fields** are audited, such as:
- Project status
- Project allocated budget

Audit records are **never updated or deleted**.

---

## Triggers

The project includes multiple triggers to enforce rules and ensure traceability.

### Audit Trigger
- Fires after updates on the `Project` table
- Tracks changes to critical fields
- Inserts records into `AuditLog`

### Automatic Timestamp Trigger
- Updates `updatedAt` and `updatedBy`
- Ensures consistent timestamping

### Business Rule Trigger
- Enforces valid task state transitions
- Prevents invalid task completion
- Rolls back invalid updates with descriptive error messages

All triggers are implemented using `CREATE OR ALTER TRIGGER` to allow safe re-deployment.

---

## Stored Procedures

Stored procedures are used to:
- Centralize business logic
- Improve security
- Ensure consistency
- Support transactional workflows

Procedures validate input data and rely on database constraints and triggers for enforcement.

---

## Transactions

The project includes **two multi-step transactional routines** demonstrating full ACID behavior.

### Transaction 1
- Performs multiple related updates
- Uses consistency checks
- Commits only if all steps succeed
- Rolls back on any violation

### Transaction 2
- Demonstrates successful commit behavior
- Verifies persistence of changes

### Error Handling
- Uses `TRY / CATCH`
- Custom error messages
- Explicit `ROLLBACK` on failure

---

## ACID Compliance

The project demonstrates:

- **Atomicity**  
  All operations succeed or fail as a unit

- **Consistency**  
  Business rules enforced via triggers and constraints

- **Isolation**  
  Transactions prevent partial updates

- **Durability**  
  Committed changes persist in the database

---

## Testing

The repository includes test scripts that verify:

- Trigger execution
- Audit log insertion
- Transaction commit behavior
- Transaction rollback behavior
- Business rule enforcement

Expected outputs are documented and reproducible.

---

## Future Integration Plan

### NoSQL Readiness
- Store logs, analytics, and historical data in NoSQL
- Improve scalability for read-heavy operations

### Frontend Integration
- REST API layer
- Role-based access
- Web or desktop client 

### AI Integration
- Incident routing of new projects to the appropriate department directly and best fit PM
- Choosing employees for tasks based on skills 
- Performance analytics and reporting

These integrations are **planned but not implemented**, as required by the project specifications.

---

## Project Structure

```text
/sql
 ├── 00_database_init
 ├── 10_tables
 ├── 20_constraints_indexes
 ├── 30_seed_data 
 ├── 40_views
 ├── 50_functions
 ├── 60_procedures
 ├── 70_security_roles
 ├── 70_security_roles1_usersCreation
 ├── 70_security_roles2_rolesAssign
 ├── 70_security_roles3_passwordSaving
 ├── 70_security_roles4_passwordAssign
 ├── 70_security_roles5_authentication
 ├── 90_triggers_audit.sql
 ├── 90_triggers_audit_2.sql
 ├── 95_transactions.sql 
