-- =====================================================================
--  Telecommunications Model - Example Queries
--  Timbr Ontology Catalog: https://github.com/WPSemantix/Timbr_Ontology_Catalogs
--  SQL reference:          https://docs.timbr.ai/doc/docs/sql/
--
--  Prerequisites
--    1. Run ../sql/telecommunications_model.sql in your knowledge graph.
--    2. The script ships with mappings to a MySQL datasource. Point the
--       mappings at your own tables if you use different data.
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

-- Concept hierarchy (person -> adult -> adults_50_plus, device -> smartphone, ...)
SELECT derived_concept, base_concept FROM timbr.SYS_INHERITANCE;

SELECT relationship_name, concept, target_concept, inverse_name
FROM timbr.SYS_RELATIONSHIPS;


-- ---------------------------------------------------------------------
-- 2. Semantic queries - relationships replace JOINs
-- ---------------------------------------------------------------------

-- Top 10 callers by total talk time.
-- `caller[person]` follows the call -> person relationship.
SELECT `caller[person].first_name` AS first_name,
       `caller[person].last_name`  AS last_name,
       `caller[person].city`       AS city,
       AGGREGATE(`measure.total_call_duration`) AS total_call_duration
FROM dtimbr.`call`
GROUP BY `caller[person].first_name`, `caller[person].last_name`, `caller[person].city`
ORDER BY total_call_duration DESC
LIMIT 10;

-- Call volume and duration per device type
SELECT `called_using[device].device_type`         AS device_type,
       COUNT(DISTINCT `call_id`)                  AS number_of_calls,
       AGGREGATE(`measure.total_call_duration`)   AS total_call_duration
FROM dtimbr.`call`
GROUP BY `called_using[device].device_type`;

-- Cross-city calling: where callers live vs. where callees live
SELECT `caller[person].city` AS caller_city,
       `callee[person].city` AS callee_city,
       COUNT(DISTINCT `call_id`) AS number_of_calls
FROM dtimbr.`call`
GROUP BY `caller[person].city`, `callee[person].city`
ORDER BY number_of_calls DESC;

-- Contracts held by each person (person -> contract)
SELECT `first_name`, `last_name`,
       `has_contract[contract].company_name`  AS provider,
       `has_contract[contract].contract_type` AS contract_type,
       `has_contract[contract].contract_date` AS contract_date
FROM dtimbr.`person`;


-- ---------------------------------------------------------------------
-- 3. Logic concepts and inheritance
-- ---------------------------------------------------------------------

-- `minor` is defined as person WHERE age < 18
SELECT `first_name`, `last_name`, `age`, `city` FROM dtimbr.`minor`;

-- Calls made from smartphones, using the `smartphone` logic concept
SELECT `owned_by[person].city` AS city,
       COUNT(DISTINCT `used_to_call[call].call_id`) AS smartphone_calls
FROM dtimbr.`smartphone`
GROUP BY `owned_by[person].city`;

-- Add your own rule: calls longer than 10 minutes
CREATE OR REPLACE CONCEPT `long_call`
  INHERITS (`call`)
  FROM timbr.`call`
  WHERE `call_duration` > 600;


-- ---------------------------------------------------------------------
-- 4. Extend the model: link contracts to companies
-- ---------------------------------------------------------------------

ALTER CONCEPT `contract` ADD CONSTRAINT `with_company`
  FOREIGN KEY (`company_name`)
  REFERENCES `company` (`company_name`)
  INVERSEOF `has_customer_contract`;

-- Which network technologies do subscribers use, by age?
SELECT `has_contract[contract].with_company[company].technology` AS technology,
       AGGREGATE(`measure.average_age`) AS average_subscriber_age,
       COUNT(DISTINCT `person_id`)      AS subscribers
FROM dtimbr.`person`
GROUP BY `has_contract[contract].with_company[company].technology`;

-- A new measure, attached to its concept
CREATE OR REPLACE MEASURE `average_call_duration` double
  DESCRIPTION = 'The average call duration'
  AS SELECT AVG(`call_duration`);
ALTER CONCEPT `call` ADD MEASURE `average_call_duration`;


-- ---------------------------------------------------------------------
-- 5. Views
-- ---------------------------------------------------------------------

CREATE OR REPLACE ONTOLOGY VIEW `call_details` AS
SELECT `call_id`,
       `started_at`,
       `call_duration`,
       `caller[person].phone_number`     AS caller_number,
       `callee[person].phone_number`     AS callee_number,
       `called_using[device].device_type` AS device_type
FROM dtimbr.`call`;

SELECT `device_type`, AVG(`call_duration`) AS avg_duration
FROM vtimbr.`call_details`
GROUP BY `device_type`;


-- ---------------------------------------------------------------------
-- 6. Graph algorithms - who are the most connected subscribers?
-- ---------------------------------------------------------------------

-- PageRank over the caller -> callee network
SELECT * FROM gtimbr.pagerank(
  SELECT `caller[person].person_id`, `callee[person].person_id`
  FROM dtimbr.`call`
);

-- Communities of people who call each other
SELECT * FROM gtimbr.louvain(
  SELECT `caller[person].person_id`, `callee[person].person_id`
  FROM dtimbr.`call`
);
