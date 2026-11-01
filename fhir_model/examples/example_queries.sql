-- =====================================================================
--  FHIR Model - Example Queries
--  Timbr Ontology Catalog: https://github.com/WPSemantix/Timbr_Ontology_Catalogs
--  SQL reference:          https://docs.timbr.ai/doc/docs/sql/
--
--  The FHIR model mirrors the HL7 FHIR resource hierarchy
--  (resource -> domainresource -> patient, observation, encounter, ...)
--  and its value sets. It ships structure-only, with no data mappings.
--
--  Prerequisites
--    1. Run ../sql/fhir_model.sql in your knowledge graph.
--    2. Map your own data (section 3); replace `ehr`.`...` with your
--       schema and tables (for example a flattened FHIR export).
--
--  Timbr schemas used below
--    timbr  - concepts as tables (own + inherited properties)
--    etimbr - timbr + properties of all derived concepts
--    dtimbr - timbr + relationship traversal and measures (no JOINs needed)
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Explore the FHIR hierarchy
-- ---------------------------------------------------------------------

-- Clinical resources that inherit from DomainResource
SELECT derived_concept FROM timbr.SYS_INHERITANCE WHERE base_concept = 'domainresource';

-- Value sets modelled as concepts
SELECT derived_concept FROM timbr.SYS_INHERITANCE WHERE base_concept = 'valuesets';

-- Relationships defined on AllergyIntolerance
SELECT relationship_name, target_concept, inverse_name
FROM timbr.SYS_RELATIONSHIPS
WHERE concept = 'allergyintolerance';


-- ---------------------------------------------------------------------
-- 2. Extend a resource with the properties you need
-- ---------------------------------------------------------------------

CREATE OR REPLACE PROPERTY `family_name` string DESCRIPTION 'Patient family name';
CREATE OR REPLACE PROPERTY `given_name`  string DESCRIPTION 'Patient given name';
CREATE OR REPLACE PROPERTY `birth_date`  date   DESCRIPTION 'Patient date of birth';
CREATE OR REPLACE PROPERTY `gender`      string DESCRIPTION 'Administrative gender';

ALTER CONCEPT `patient` ADD PROPERTY `family_name`;
ALTER CONCEPT `patient` ADD PROPERTY `given_name`;
ALTER CONCEPT `patient` ADD PROPERTY `birth_date`;
ALTER CONCEPT `patient` ADD PROPERTY `gender`;

-- Link AllergyIntolerance directly to Patient
ALTER CONCEPT `allergyintolerance` ADD CONSTRAINT `for_patient`
  FOREIGN KEY (`patient`)
  REFERENCES `patient` (`resource_id`)
  INVERSEOF `has_allergy`;


-- ---------------------------------------------------------------------
-- 3. Map your data (template)
-- ---------------------------------------------------------------------

CREATE OR REPLACE MAPPING `map_patient` INTO (`patient`) AS
SELECT `id`          AS `resource_id`,
       `family`      AS `family_name`,
       `given`       AS `given_name`,
       `birth_date`  AS `birth_date`,
       `gender`      AS `gender`
FROM `ehr`.`patient`;

CREATE OR REPLACE MAPPING `map_allergyintolerance` INTO (`allergyintolerance`) AS
SELECT `id`             AS `resource_id`,
       `patient_id`     AS `patient`,
       `substance_code` AS `substance`,
       `category`       AS `category`,
       `criticality`    AS `criticality`,
       `status`         AS `status`,
       `recorded_date`  AS `recordeddate`
FROM `ehr`.`allergy_intolerance`;


-- ---------------------------------------------------------------------
-- 4. Semantic queries
-- ---------------------------------------------------------------------

-- Allergies per patient (allergyintolerance -> patient)
SELECT `for_patient[patient].family_name` AS family_name,
       `for_patient[patient].given_name`  AS given_name,
       `substance`, `criticality`, `status`
FROM dtimbr.`allergyintolerance`;

-- The inverse direction: patients with high-criticality allergies
SELECT `resource_id`, `family_name`, `given_name`,
       COUNT(DISTINCT `has_allergy[allergyintolerance].resource_id`) AS high_criticality_allergies
FROM dtimbr.`patient`
WHERE `has_allergy[allergyintolerance].criticality` = 'high'
GROUP BY `resource_id`, `family_name`, `given_name`;

-- Allergy counts by category and criticality
SELECT `category`, `criticality`, COUNT(DISTINCT `resource_id`) AS allergies
FROM dtimbr.`allergyintolerance`
GROUP BY `category`, `criticality`;

-- One query across every clinical resource type.
-- etimbr exposes properties of all derived concepts; entity_type tells
-- you which resource each row is.
SELECT `entity_type`, COUNT(1) AS resources
FROM etimbr.`domainresource`
GROUP BY `entity_type`;


-- ---------------------------------------------------------------------
-- 5. Logic concepts and measures
-- ---------------------------------------------------------------------

CREATE OR REPLACE CONCEPT `active_allergy`
  INHERITS (`allergyintolerance`)
  DESCRIPTION 'Allergies and intolerances with an active status'
  FROM timbr.`allergyintolerance`
  WHERE `status` = 'active';

CREATE OR REPLACE MEASURE `count_of_patient` bigint
  DESCRIPTION = 'The number of unique patients'
  AS SELECT COUNT(DISTINCT `resource_id`);
ALTER CONCEPT `patient` ADD MEASURE `count_of_patient`;

SELECT `gender`, AGGREGATE(`measure.count_of_patient`) AS patients
FROM dtimbr.`patient`
GROUP BY `gender`;

SELECT `substance`, COUNT(DISTINCT `patient`) AS patients
FROM dtimbr.`active_allergy`
GROUP BY `substance`
ORDER BY patients DESC
LIMIT 20;
