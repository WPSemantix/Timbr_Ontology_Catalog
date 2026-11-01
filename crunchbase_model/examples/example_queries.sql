-- =====================================================================
--  Crunchbase Model - Example Queries
--  Timbr Ontology Catalog: https://github.com/WPSemantix/Timbr_Ontology_Catalogs
--  SQL reference:          https://docs.timbr.ai/doc/docs/sql/
--
--  Prerequisites
--    1. Run ../sql/crunchbase_model.sql in your knowledge graph.
--    2. The model ships without data mappings. Section 2 shows how to map
--       your own tables; replace `cb`.`...` with your schema and tables.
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

-- organization -> company -> web_company, software_company, ...
SELECT derived_concept FROM timbr.SYS_INHERITANCE WHERE base_concept = 'company';


-- ---------------------------------------------------------------------
-- 2. Map your data (template)
-- ---------------------------------------------------------------------

CREATE OR REPLACE MAPPING `map_funding_round` INTO (`funding_round`) AS
SELECT `funding_round_id`   AS `funding_round_id`,
       `object_id`          AS `organization_id`,
       `funded_at`          AS `funded_at`,
       `funding_round_type` AS `funding_round_type`,
       `funding_round_code` AS `funding_round_code`,
       `raised_amount_usd`  AS `raised_amount_usd`,
       `participants`       AS `participants`
FROM `cb`.`funding_rounds`;


-- ---------------------------------------------------------------------
-- 3. Measures
-- ---------------------------------------------------------------------

CREATE OR REPLACE MEASURE `total_raised_usd` double
  DESCRIPTION = 'Total amount raised in USD'
  AS SELECT SUM(`raised_amount_usd`);
CREATE OR REPLACE MEASURE `count_of_funding_round` bigint
  DESCRIPTION = 'The number of unique funding rounds'
  AS SELECT COUNT(DISTINCT `funding_round_id`);
ALTER CONCEPT `funding_round` ADD MEASURE `total_raised_usd`;
ALTER CONCEPT `funding_round` ADD MEASURE `count_of_funding_round`;


-- ---------------------------------------------------------------------
-- 4. Semantic queries - relationships replace JOINs
-- ---------------------------------------------------------------------

-- Capital raised per industry and round type (funding_round -> company)
SELECT `funding_of[company].category_code` AS industry,
       `funding_round_type`,
       AGGREGATE(`measure.count_of_funding_round`) AS rounds,
       AGGREGATE(`measure.total_raised_usd`)       AS raised_usd
FROM dtimbr.`funding_round`
GROUP BY `funding_of[company].category_code`, `funding_round_type`
ORDER BY raised_usd DESC;

-- Who invested in software companies? (software_company -> funding_round -> person)
SELECT `organization_name`,
       `investment[funding_round].funding_round_code`          AS round,
       `investment[funding_round].invested_by[person].full_name` AS investor
FROM dtimbr.`software_company`
WHERE `investment[funding_round].invested_by[person].full_name` IS NOT NULL;

-- Acquisitions: acquirer and acquired company
SELECT `organization_name`                          AS acquirer,
       `has_acquired[company].organization_name`    AS acquired_company,
       `has_acquired[company].category_code`        AS acquired_industry
FROM dtimbr.`company`
WHERE `has_acquired[company].organization_name` IS NOT NULL;

-- IPO valuations by industry (company -> ipo)
SELECT `category_code`,
       COUNT(DISTINCT `company_ipo[ipo].ipo_id`)  AS ipos,
       AVG(`company_ipo[ipo].valuation_amount`)   AS avg_valuation
FROM dtimbr.`company`
GROUP BY `category_code`
ORDER BY ipos DESC;

-- Where founders and employees studied (person -> degree)
SELECT `has_degree[degree].institution` AS institution,
       COUNT(DISTINCT `person_id`)       AS people
FROM dtimbr.`person`
GROUP BY `has_degree[degree].institution`
ORDER BY people DESC
LIMIT 20;


-- ---------------------------------------------------------------------
-- 5. Logic concepts
-- ---------------------------------------------------------------------

-- `web_company` is defined as company WHERE category_code = 'web'
SELECT `organization_name`, `funding_total_usd`, `founded_at`
FROM dtimbr.`web_company`
ORDER BY `funding_total_usd` DESC
LIMIT 20;

-- Add your own segment: unicorns (post-money valuation of $1B or more)
CREATE OR REPLACE CONCEPT `unicorn_company`
  INHERITS (`company`)
  DESCRIPTION 'Companies with at least one round valued at 1B USD or more'
  FROM dtimbr.`company`
  WHERE `investment[funding_round].post_money_valuation_usd` >= 1000000000;


-- ---------------------------------------------------------------------
-- 6. Cubes
-- ---------------------------------------------------------------------

CREATE OR REPLACE ONTOLOGY CUBE `funding_cube` AS
SELECT `funding_round_type`,
       `funded_at`,
       `funding_of[company].category_code` AS industry,
       `funding_of[company].country_code`  AS country_code,
       `measure.count_of_funding_round`,
       `measure.total_raised_usd`
FROM dtimbr.`funding_round`;

SELECT `country_code`, YEAR(`funded_at`) AS funding_year,
       AGGREGATE(`measure.total_raised_usd`) AS raised_usd
FROM vtimbr.`funding_cube`
GROUP BY `country_code`, YEAR(`funded_at`);


-- ---------------------------------------------------------------------
-- 7. Graph algorithms - investor communities
-- ---------------------------------------------------------------------

-- Louvain community detection over investor -> funded company links
SELECT * FROM gtimbr.louvain(
  SELECT `organization_id`, `made_investment[funding_round].organization_id`
  FROM dtimbr.`financial_organization`
  LIMIT 1000
);
