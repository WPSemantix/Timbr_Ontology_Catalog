-- =====================================================================
--  Customer 360 Model - Example Queries
--  Timbr Ontology Catalog: https://github.com/WPSemantix/Timbr_Ontology_Catalogs
--  SQL reference:          https://docs.timbr.ai/doc/docs/sql/
--
--  Prerequisites
--    1. Run ../sql/customer_360_model.sql in your knowledge graph.
--    2. The model ships without data mappings. Section 2 shows how to map
--       your own tables; replace `crm`.`...` with your schema and tables.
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

SELECT relationship_name, concept, target_concept, inverse_name
FROM timbr.SYS_RELATIONSHIPS;

-- Which concepts still need a mapping?
SELECT c.concept
FROM timbr.SYS_CONCEPTS c
LEFT JOIN timbr.SYS_CONCEPT_MAPPINGS m ON c.concept = m.concept
WHERE m.mapping_name IS NULL;


-- ---------------------------------------------------------------------
-- 2. Map your data (template)
-- ---------------------------------------------------------------------

CREATE OR REPLACE MAPPING `map_customer` INTO (`customer`) AS
SELECT `customer_id`     AS `customerid`,
       `gender`          AS `gender`,
       `marital_status`  AS `marital_status`,
       `education_level` AS `education_level`,
       `age`             AS `customer_age`
FROM `crm`.`customers`;

CREATE OR REPLACE MAPPING `map_customeraccount` INTO (`customeraccount`) AS
SELECT `customer_id`        AS `customerid`,
       `income_k`           AS `income_thousands`,
       `debt_to_income`     AS `debtincomeratio`,
       `card_debt_k`        AS `card_debt_thousands`,
       `other_debt_k`       AS `other_debt_thousands`,
       `defaulted`          AS `defaulted_flag`
FROM `crm`.`accounts`;


-- ---------------------------------------------------------------------
-- 3. Semantic queries - relationships replace JOINs
-- ---------------------------------------------------------------------

-- A single 360 row per customer: profile + account + churn + risk score
SELECT `customerid`,
       `gender`,
       `customer_age`,
       `has_account[customeraccount].income_thousands`      AS income_thousands,
       `has_account[customeraccount].debtincomeratio`       AS debt_income_ratio,
       `has_churn_info[churn_info].credit_score`            AS credit_score,
       `has_churn_info[churn_info].tenure`                  AS tenure,
       `risk_of_churn[churnriskrating].churn_score_1`       AS churn_score
FROM dtimbr.`customer`
LIMIT 100;

-- Card spending behaviour by education level (customer -> account -> transactions)
SELECT `education_level`,
       AVG(`has_account[customeraccount].has_transactions[accounttransactions].total_trans_amt`)       AS avg_transaction_amount,
       AVG(`has_account[customeraccount].has_transactions[accounttransactions].avg_utilization_ratio`) AS avg_utilization
FROM dtimbr.`customer`
GROUP BY `education_level`;

-- Retention offers (treatments) given to churned customers
SELECT `has_treatment[treatment].treatment` AS treatment,
       COUNT(DISTINCT `customerid`)         AS customers
FROM dtimbr.`churn_info`
GROUP BY `has_treatment[treatment].treatment`;


-- ---------------------------------------------------------------------
-- 4. Logic concepts (segments defined once, reused everywhere)
-- ---------------------------------------------------------------------

-- `high_value_customer_account` = income_thousands > 60
SELECT `customerid`, `income_thousands`,
       `of_customer[customer].risk_of_churn[churnriskrating].churn_score_1` AS churn_score
FROM dtimbr.`high_value_customer_account`;

-- High-value customers who are also at high churn risk
SELECT `customerid`, `churn_score_1`, `churn_score_2`
FROM dtimbr.`churn_high_risk_rating`
WHERE `of_customer[customer].has_account[customeraccount].income_thousands` > 60;

-- Add your own segment: customers who defaulted
CREATE OR REPLACE CONCEPT `defaulted_customer_account`
  INHERITS (`customeraccount`)
  DESCRIPTION 'Customer accounts that have defaulted'
  FROM timbr.`customeraccount`
  WHERE `defaulted_flag` = true;


-- ---------------------------------------------------------------------
-- 5. Measures
-- ---------------------------------------------------------------------

-- Adjust the churn value ('1') to match how churn is encoded in your data
CREATE OR REPLACE MEASURE `count_of_customer` bigint
  DESCRIPTION = 'The number of unique customers'
  AS SELECT COUNT(DISTINCT `customerid`);
CREATE OR REPLACE MEASURE `count_of_churned_customer` bigint
  DESCRIPTION = 'The number of customers who churned'
  AS SELECT `count_of_customer` WHERE `churn` = '1';
CREATE OR REPLACE MEASURE `churn_rate` double
  DESCRIPTION = 'Share of customers who churned'
  AS SELECT CASE WHEN `count_of_customer` = 0 THEN NULL
                 ELSE `count_of_churned_customer` / `count_of_customer` END;

ALTER CONCEPT `churn_info` ADD MEASURE `count_of_customer`;
ALTER CONCEPT `churn_info` ADD MEASURE `count_of_churned_customer`;
ALTER CONCEPT `churn_info` ADD MEASURE `churn_rate`;

SELECT `country`, `age_group`,
       AGGREGATE(`measure.count_of_customer`) AS customers,
       AGGREGATE(`measure.churn_rate`)        AS churn_rate
FROM dtimbr.`churn_info`
GROUP BY `country`, `age_group`
ORDER BY churn_rate DESC;


-- ---------------------------------------------------------------------
-- 6. Views and cubes
-- ---------------------------------------------------------------------

CREATE OR REPLACE ONTOLOGY CUBE `churn_cube` AS
SELECT `country`,
       `age_group`,
       `balance_group`,
       `products_number`,
       `has_treatment[treatment].treatment` AS treatment,
       `measure.count_of_customer`,
       `measure.churn_rate`
FROM dtimbr.`churn_info`;

SELECT `balance_group`, AGGREGATE(`measure.churn_rate`) AS churn_rate
FROM vtimbr.`churn_cube`
GROUP BY `balance_group`;
