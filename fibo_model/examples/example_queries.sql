-- =====================================================================
--  FIBO Model - Example Queries
--  Timbr Ontology Catalog: https://github.com/WPSemantix/Timbr_Ontology_Catalogs
--  SQL reference:          https://docs.timbr.ai/doc/docs/sql/
--
--  The FIBO (Financial Industry Business Ontology) model is a large,
--  structure-only ontology: deep inheritance, many relationships, and no
--  data mappings. These examples show how to navigate it, map your data
--  into it and query it with semantic SQL.
--
--  Prerequisites
--    1. Run ../sql/fibo_model.sql in your knowledge graph.
--    2. Map your own data (section 3); replace `ref`.`...` with your
--       schema and tables.
--
--  Timbr schemas used below
--    timbr  - concepts as tables (own + inherited properties)
--    etimbr - timbr + properties of all derived concepts
--    dtimbr - timbr + relationship traversal and measures (no JOINs needed)
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Navigate a large ontology with system tables
-- ---------------------------------------------------------------------

-- How big is it?
SELECT COUNT(1) AS concepts FROM timbr.SYS_CONCEPTS;

-- The time-interval branch of the hierarchy
SELECT derived_concept, base_concept
FROM timbr.SYS_INHERITANCE
WHERE base_concept IN ('timeinterval', 'recurrenceinterval', 'businessrecurrenceinterval');

-- Concepts with more than one parent (multiple inheritance)
SELECT derived_concept, COUNT(base_concept) AS parents
FROM timbr.SYS_INHERITANCE
GROUP BY derived_concept
HAVING COUNT(base_concept) > 1;

-- What can an autonomous agent (person, organization, ...) relate to?
SELECT relationship_name, target_concept, inverse_name
FROM timbr.SYS_RELATIONSHIPS
WHERE concept = 'autonomousagent';

-- Inspect one concept
SHOW CREATE CONCEPT `controlledparty`;


-- ---------------------------------------------------------------------
-- 2. Export
-- ---------------------------------------------------------------------

-- Round-trip the model back to OWL, or to SQL DDL
EXPORT ONTOLOGY OWL;
EXPORT ONTOLOGY EXTENDED;


-- ---------------------------------------------------------------------
-- 3. Map your data (template)
-- ---------------------------------------------------------------------

CREATE OR REPLACE MAPPING `map_jurisdiction` INTO (`jurisdiction`) AS
SELECT `iso_country_code` AS `resource_id`
FROM `ref`.`countries`;

-- Currencies, linked to the jurisdiction where they are legal tender
CREATE OR REPLACE MAPPING `map_currency` INTO (`currency`) AS
SELECT `iso_currency_code` AS `resource_id`,
       `iso_country_code`  AS `istenderin`
FROM `ref`.`currencies`;

-- Laws and the agents (people, organizations) they constrain
CREATE OR REPLACE MAPPING `map_law` INTO (`law`) AS
SELECT `regulation_id`   AS `resource_id`,
       `regulated_party` AS `constrains`
FROM `ref`.`regulations`;

-- Agreements and their contractual elements
CREATE OR REPLACE MAPPING `map_agreement` INTO (`agreement`) AS
SELECT `agreement_id` AS `resource_id`,
       `clause_id`    AS `hascontractualelement`
FROM `ref`.`agreement_clauses`;


-- ---------------------------------------------------------------------
-- 4. Semantic queries
-- ---------------------------------------------------------------------

-- Currencies and the jurisdiction they are tender in
SELECT `resource_id`                        AS currency,
       `istenderin[jurisdiction].resource_id` AS jurisdiction
FROM dtimbr.`currency`;

-- How many regulated parties does each law constrain?
SELECT `resource_id`                                 AS law,
       COUNT(DISTINCT `constrains[autonomousagent].resource_id`) AS constrained_agents
FROM dtimbr.`law`
GROUP BY `resource_id`
ORDER BY constrained_agents DESC;

-- Agreements with their contractual elements
SELECT `resource_id`                                         AS agreement,
       `hascontractualelement[contractualelement].resource_id` AS contractual_element
FROM dtimbr.`agreement`;

-- SKOS-style vocabularies: concept schemes and their top concepts
SELECT `resource_id`                        AS concept_scheme,
       `hastopconcept[concept].resource_id` AS top_concept
FROM dtimbr.`conceptscheme`;

-- Inheritance at work: querying a parent returns rows of every child.
-- etimbr also exposes properties defined only on child concepts, such as
-- `hasdurationvalue` on `duration`.
SELECT `entity_type`, `resource_id`, `hasdurationvalue`
FROM etimbr.`timeinterval`;


-- ---------------------------------------------------------------------
-- 5. Extend the ontology
-- ---------------------------------------------------------------------

-- A business rule as a logic concept
CREATE OR REPLACE CONCEPT `euro_currency`
  INHERITS (`currency`)
  DESCRIPTION 'The euro'
  FROM timbr.`currency`
  WHERE `resource_id` = 'EUR';

-- A measure on currencies
CREATE OR REPLACE MEASURE `count_of_currency` bigint
  DESCRIPTION = 'The number of unique currencies'
  AS SELECT COUNT(DISTINCT `resource_id`);
ALTER CONCEPT `currency` ADD MEASURE `count_of_currency`;

SELECT `istenderin[jurisdiction].resource_id` AS jurisdiction,
       AGGREGATE(`measure.count_of_currency`) AS currencies
FROM dtimbr.`currency`
GROUP BY `istenderin[jurisdiction].resource_id`;


-- ---------------------------------------------------------------------
-- 6. Ontology readiness tests
-- ---------------------------------------------------------------------

CREATE OR REPLACE TESTSUITE fibo_checks DESCRIPTION 'Structural checks for the FIBO graph';

ALTER TESTSUITE fibo_checks ADD TEST ontology_structure_valid OPTIONS (
  assertion   = 'no_error',
  description = 'The ontology definition compiles cleanly.'
) AS VALIDATE ONTOLOGY;
