# Human Resources Model

[← Back to the catalog](../README.md) · [SQL script](./sql/human_resources_model.sql) · [Example queries](./examples/example_queries.sql) · [Setup tutorial](./tutorial)

## Overview
The Human Resources Model is designed to represent the core components and activities involved in managing employee relations, benefits, and performance within an organization. This model helps HR departments track and manage employee records, benefits, performance reviews, and training sessions, ensuring efficient human resource operations and employee satisfaction.

## Key Concepts
- **Employee**: Represents individuals employed by the organization.
- **Department**: Tracks the different departments within the organization.
- **Payroll Record**: Manages payroll information for employees.
- **Performance Review**: Tracks employee performance evaluations and feedback.
- **Training Session**: Organizes employee training programs and development sessions.

## Human Resources Diagram

![Attached Image of Model](./model.png)

The model in Timbr’s Ontology Explorer, which provides a graphical interface to easily view and manage the concepts, properties, and relationships of the business model.

## SQL Setup
To implement the Human Resources Model in Timbr, simply run the SQL script found in the [SQL Folder](./sql). This script will create the necessary entities and relationships within your knowledge graph.

## Implementation Guide
For step-by-step instructions on setting up this model in Timbr, refer to the tutorial located in the [Tutorial Folder](./tutorial). It will guide you through the process of accessing Timbr, creating a new knowledge graph, and running the SQL script in the SQL editor.

## Example Queries
Ready-to-run examples live in [`examples/example_queries.sql`](./examples/example_queries.sql). They cover exploring the model through system tables, mapping your data, semantic queries that use relationships instead of JOINs, measures, logic concepts, views and cubes. See the [Timbr SQL reference](https://docs.timbr.ai/doc/docs/sql/) for the full syntax.

Headcount and average salary by department and city (employee -> department -> location):

```sql
SELECT `employee_department[department].department_name`                      AS department,
       `employee_department[department].department_location[location].city` AS city,
       AGGREGATE(`measure.headcount`)      AS headcount,
       AGGREGATE(`measure.average_salary`) AS average_salary
FROM dtimbr.`employee`
GROUP BY `employee_department[department].department_name`,
         `employee_department[department].department_location[location].city`;
```

Walk the org chart through the self-referencing `employee_manager` relationship:

```sql
SELECT `first_name`, `last_name`,
       `employee_manager[employee].last_name`                            AS manager,
       `employee_manager[employee].employee_manager[employee].last_name` AS skip_level_manager
FROM dtimbr.`employee`;
```
