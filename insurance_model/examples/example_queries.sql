-- =====================================================================
--  Insurance Model - Example Queries
--  Timbr Ontology Catalog: https://github.com/WPSemantix/Timbr_Ontology_Catalogs
--  SQL reference:          https://docs.timbr.ai/doc/docs/sql/
--
--  Prerequisites
--    1. Run ../sql/insurance_model.sql in your knowledge graph.
--    2. The model ships without data mappings. Section 2 shows how to map
--       your own tables; replace `pc`.`...` with your schema and tables.
--
--  Timbr schemas used below
--    timbr  - concepts as tables (own + inherited properties)
--    dtimbr - timbr + relationship traversal and measures (no JOINs needed)
--    vtimbr - ontology views and cubes
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Explore the model
-- ---------------------------------------------------------------------

SELECT concept, description FROM timbr.SYS_CONCEPTS;

-- The path from policy to premium and from claim to payments
SELECT relationship_name, concept, target_concept, inverse_name
FROM timbr.SYS_RELATIONSHIPS
WHERE concept IN ('policy', 'policy_coverage_detail', 'policy_amount', 'claim', 'claim_amount');


-- ---------------------------------------------------------------------
-- 2. Map your data (template)
-- ---------------------------------------------------------------------

CREATE OR REPLACE MAPPING `map_claim` INTO (`claim`) AS
SELECT `claim_id`          AS `claim_identifier`,
       `claim_number`      AS `company_claim_number`,
       `status`            AS `claim_status_code`,
       `open_date`         AS `claim_open_date`,
       `close_date`        AS `claim_close_date`,
       `reported_date`     AS `claim_reported_date`,
       `catastrophe_id`    AS `catastrophe_identifier`,
       `insured_object_id` AS `insurable_object_identifier`,
       `description`       AS `claim_description`
FROM `pc`.`claims`;


-- ---------------------------------------------------------------------
-- 3. Measures that traverse relationships
-- ---------------------------------------------------------------------

-- Measures can aggregate over related concepts using bracket notation
CREATE OR REPLACE MEASURE `total_loss_paid` double
  DESCRIPTION = 'Total loss payments across claim amounts'
  AS SELECT SUM(`has_claim_amount[claim_amount].has_loss_payment[loss_payment].losspaymentamount`);
CREATE OR REPLACE MEASURE `total_loss_reserved` double
  DESCRIPTION = 'Total loss reserves across claim amounts'
  AS SELECT SUM(`has_claim_amount[claim_amount].has_loss_reserve[loss_reserve].lossreserveamount`);
CREATE OR REPLACE MEASURE `count_of_claim` bigint
  DESCRIPTION = 'The number of unique claims'
  AS SELECT COUNT(DISTINCT `claim_identifier`);
ALTER CONCEPT `claim` ADD MEASURE `total_loss_paid`;
ALTER CONCEPT `claim` ADD MEASURE `total_loss_reserved`;
ALTER CONCEPT `claim` ADD MEASURE `count_of_claim`;

CREATE OR REPLACE MEASURE `total_premium` double
  DESCRIPTION = 'Total premium amount'
  AS SELECT SUM(`premiumamount`);
ALTER CONCEPT `premium` ADD MEASURE `total_premium`;


-- ---------------------------------------------------------------------
-- 4. Semantic queries - relationships replace JOINs
-- ---------------------------------------------------------------------

-- Claims, paid losses and reserves by claim status
SELECT `claim_status_code`,
       AGGREGATE(`measure.count_of_claim`)      AS claims,
       AGGREGATE(`measure.total_loss_paid`)     AS loss_paid,
       AGGREGATE(`measure.total_loss_reserved`) AS loss_reserved
FROM dtimbr.`claim`
GROUP BY `claim_status_code`;

-- Claims linked to a catastrophe event
SELECT `has_catastrophe[catastrophe].catastrophe_identifier` AS catastrophe,
       AGGREGATE(`measure.count_of_claim`)                   AS claims,
       AGGREGATE(`measure.total_loss_paid`)                  AS loss_paid
FROM dtimbr.`claim`
WHERE `catastrophe_identifier` IS NOT NULL
GROUP BY `has_catastrophe[catastrophe].catastrophe_identifier`
ORDER BY loss_paid DESC;

-- Premium by policy status (policy -> coverage -> amount -> premium)
SELECT `status_code`,
       SUM(`has_policy_coverage_detail[policy_coverage_detail].has_policy_amount[policy_amount].has_premium[premium].premiumamount`) AS total_premium
FROM dtimbr.`policy`
GROUP BY `status_code`;

-- Policy holders and the coverages they hold
SELECT `policy_number`,
       `has_policy_holder[policy_holder].policyholderid`                          AS policy_holder,
       `has_policy_coverage_detail[policy_coverage_detail].coverage_description` AS coverage,
       `has_policy_coverage_detail[policy_coverage_detail].expiration_date`      AS expires_on
FROM dtimbr.`policy`;

-- Claim cycle time in days
SELECT `claim_status_code`,
       AVG(DATEDIFF(`claim_close_date`, `claim_open_date`)) AS avg_days_to_close
FROM dtimbr.`claim`
WHERE `claim_close_date` IS NOT NULL
GROUP BY `claim_status_code`;


-- ---------------------------------------------------------------------
-- 5. Logic concepts
-- ---------------------------------------------------------------------

CREATE OR REPLACE CONCEPT `open_claim`
  INHERITS (`claim`)
  DESCRIPTION 'Claims that have not been closed'
  FROM timbr.`claim`
  WHERE `claim_close_date` IS NULL;

CREATE OR REPLACE CONCEPT `reopened_claim`
  INHERITS (`claim`)
  DESCRIPTION 'Claims that were reopened after closing'
  FROM timbr.`claim`
  WHERE `claim_reopen_date` IS NOT NULL;

SELECT `company_claim_number`, `claim_open_date`, `claim_description`
FROM dtimbr.`open_claim`
ORDER BY `claim_open_date`;


-- ---------------------------------------------------------------------
-- 6. Cubes
-- ---------------------------------------------------------------------

CREATE OR REPLACE ONTOLOGY CUBE `claims_cube` AS
SELECT `claim_status_code`,
       `claim_open_date`,
       `has_catastrophe[catastrophe].catastrophe_identifier` AS catastrophe,
       `measure.count_of_claim`,
       `measure.total_loss_paid`,
       `measure.total_loss_reserved`
FROM dtimbr.`claim`;

SELECT YEAR(`claim_open_date`) AS claim_year,
       AGGREGATE(`measure.total_loss_paid`) AS loss_paid
FROM vtimbr.`claims_cube`
GROUP BY YEAR(`claim_open_date`);
