-- =====================================================================
--  Human Resources Model - Example Queries
--  Timbr Ontology Catalog: https://github.com/WPSemantix/Timbr_Ontology_Catalogs
--  SQL reference:          https://docs.timbr.ai/doc/docs/sql/
--
--  Prerequisites
--    1. Run ../sql/human_resources_model.sql in your knowledge graph.
--    2. The model ships without data mappings. Section 2 shows how to map
--       your own tables; replace `hris`.`...` with your schema and tables.
--
--  Timbr schemas used below
--    timbr  - concepts as tables (own + inherited properties)
--    dtimbr - timbr + relationship traversal and measures (no JOINs needed)
--    vtimbr - ontology views and cubes
--    gtimbr - graph algorithms
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Explore the model
-- ---------------------------------------------------------------------

SELECT concept, description FROM timbr.SYS_CONCEPTS;

SELECT relationship_name, concept, target_concept, inverse_name
FROM timbr.SYS_RELATIONSHIPS;


-- ---------------------------------------------------------------------
-- 2. Map your data (template)
-- ---------------------------------------------------------------------

CREATE OR REPLACE MAPPING `map_employee` INTO (`employee`) AS
SELECT `emp_id`     AS `employee_id`,
       `first_name` AS `first_name`,
       `last_name`  AS `last_name`,
       `email`      AS `email`,
       `dept_id`    AS `department_id`,
       `manager_id` AS `manager_id`,
       `hire_date`  AS `hire_date`,
       `salary`     AS `salary`,
       `status`     AS `status`
FROM `hris`.`employees`;


-- ---------------------------------------------------------------------
-- 3. Measures
-- ---------------------------------------------------------------------

CREATE OR REPLACE MEASURE `headcount` bigint
  DESCRIPTION = 'The number of unique employees'
  AS SELECT COUNT(DISTINCT `employee_id`);
CREATE OR REPLACE MEASURE `average_salary` double
  DESCRIPTION = 'The average employee salary'
  AS SELECT AVG(`salary`);
ALTER CONCEPT `employee` ADD MEASURE `headcount`;
ALTER CONCEPT `employee` ADD MEASURE `average_salary`;

CREATE OR REPLACE MEASURE `average_performance_score` double
  DESCRIPTION = 'The average performance review score'
  AS SELECT AVG(`performance_score`);
ALTER CONCEPT `performance_review` ADD MEASURE `average_performance_score`;

CREATE OR REPLACE MEASURE `total_net_pay` double
  DESCRIPTION = 'The total net pay'
  AS SELECT SUM(`net_pay`);
ALTER CONCEPT `payroll_record` ADD MEASURE `total_net_pay`;


-- ---------------------------------------------------------------------
-- 4. Semantic queries - relationships replace JOINs
-- ---------------------------------------------------------------------

-- Headcount and average salary by department and city
-- (employee -> department -> location)
SELECT `employee_department[department].department_name`                              AS department,
       `employee_department[department].department_location[location].city`         AS city,
       AGGREGATE(`measure.headcount`)      AS headcount,
       AGGREGATE(`measure.average_salary`) AS average_salary
FROM dtimbr.`employee`
GROUP BY `employee_department[department].department_name`,
         `employee_department[department].department_location[location].city`
ORDER BY headcount DESC;

-- Org chart: each employee with their manager and skip-level manager
SELECT `first_name`, `last_name`,
       `employee_manager[employee].first_name`                             AS manager_first_name,
       `employee_manager[employee].last_name`                              AS manager_last_name,
       `employee_manager[employee].employee_manager[employee].last_name`   AS skip_level_manager
FROM dtimbr.`employee`;

-- Performance by department (review -> employee -> department)
SELECT `review_for_employee[employee].employee_department[department].department_name` AS department,
       AGGREGATE(`measure.average_performance_score`) AS avg_score
FROM dtimbr.`performance_review`
WHERE YEAR(`review_date`) = YEAR(CURRENT_DATE)
GROUP BY `review_for_employee[employee].employee_department[department].department_name`;

-- Net payroll per department (payroll_record -> employee -> department)
SELECT `payroll_for_employee[employee].employee_department[department].department_name` AS department,
       AGGREGATE(`measure.total_net_pay`) AS total_net_pay
FROM dtimbr.`payroll_record`
GROUP BY `payroll_for_employee[employee].employee_department[department].department_name`;

-- Training load per instructor (training_session -> employee)
SELECT `training_instructor[employee].first_name` AS instructor_first_name,
       `training_instructor[employee].last_name`  AS instructor_last_name,
       COUNT(DISTINCT `training_id`)              AS sessions
FROM dtimbr.`training_session`
GROUP BY `training_instructor[employee].first_name`, `training_instructor[employee].last_name`;


-- ---------------------------------------------------------------------
-- 5. Logic concepts
-- ---------------------------------------------------------------------

CREATE OR REPLACE CONCEPT `active_employee`
  INHERITS (`employee`)
  DESCRIPTION 'Employees whose status is Active'
  FROM timbr.`employee`
  WHERE `status` = 'Active';

-- Logic concepts can use relationships too (note the dtimbr source)
CREATE OR REPLACE CONCEPT `top_performer`
  INHERITS (`employee`)
  DESCRIPTION 'Employees with at least one review score of 4 or higher'
  FROM dtimbr.`employee`
  WHERE `employee_reviews[performance_review].performance_score` >= 4;

SELECT `first_name`, `last_name`,
       `employee_department[department].department_name` AS department
FROM dtimbr.`top_performer`;


-- ---------------------------------------------------------------------
-- 6. Views
-- ---------------------------------------------------------------------

CREATE OR REPLACE ONTOLOGY VIEW `employee_directory` AS
SELECT `employee_id`, `first_name`, `last_name`, `email`, `phone_number`, `hire_date`,
       `employee_department[department].department_name`                      AS department,
       `employee_department[department].department_location[location].city`   AS city,
       `employee_manager[employee].email`                                     AS manager_email
FROM dtimbr.`employee`;

SELECT * FROM vtimbr.`employee_directory` WHERE `department` = 'Engineering';


-- ---------------------------------------------------------------------
-- 7. Graph algorithms - who sits at the centre of the org?
-- ---------------------------------------------------------------------

SELECT * FROM gtimbr.pagerank(
  SELECT `employee_id`, `employee_manager[employee].employee_id`
  FROM dtimbr.`employee`
);
