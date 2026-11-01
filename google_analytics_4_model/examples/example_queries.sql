-- =====================================================================
--  Google Analytics 4 Model - Example Queries
--  Timbr Ontology Catalog: https://github.com/WPSemantix/Timbr_Ontology_Catalogs
--  SQL reference:          https://docs.timbr.ai/doc/docs/sql/
--
--  Prerequisites
--    1. Run ../sql/google_analytics_4_model.sql in your knowledge graph.
--    2. The model ships without data mappings. Section 2 shows how to map
--       a flattened GA4 BigQuery export; replace `ga4`.`...` with your
--       dataset and tables.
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

SELECT concept, property_name, property_type
FROM timbr.SYS_CONCEPT_PROPERTIES
WHERE concept = 'event';


-- ---------------------------------------------------------------------
-- 2. Map your data (template)
-- ---------------------------------------------------------------------

CREATE OR REPLACE MAPPING `map_event` INTO (`event`) AS
SELECT `user_id`         AS `user_id`,
       `user_pseudo_id`  AS `user_pseudo_id`,
       `event_timestamp` AS `event_timestamp`,
       `event_date`      AS `event_date`,
       `event_name`      AS `event_name`,
       `platform`        AS `platform`,
       `stream_id`       AS `stream_id`
FROM `ga4`.`events_flat`;


-- ---------------------------------------------------------------------
-- 3. Measures
-- ---------------------------------------------------------------------

CREATE OR REPLACE MEASURE `count_of_users` bigint
  DESCRIPTION = 'The number of unique users'
  AS SELECT COUNT(DISTINCT `user_pseudo_id`);
CREATE OR REPLACE MEASURE `count_of_events` bigint
  DESCRIPTION = 'The number of events'
  AS SELECT COUNT(1);
ALTER CONCEPT `event` ADD MEASURE `count_of_users`;
ALTER CONCEPT `event` ADD MEASURE `count_of_events`;

CREATE OR REPLACE MEASURE `total_purchase_revenue_usd` double
  DESCRIPTION = 'Total purchase revenue in USD'
  AS SELECT SUM(`purchase_revenue_in_usd`);
CREATE OR REPLACE MEASURE `count_of_transaction` bigint
  DESCRIPTION = 'The number of unique transactions'
  AS SELECT COUNT(DISTINCT `transaction_id`);
CREATE OR REPLACE MEASURE `average_order_value_usd` double
  DESCRIPTION = 'Average purchase revenue per transaction in USD'
  AS SELECT CASE WHEN `count_of_transaction` = 0 THEN NULL
                 ELSE `total_purchase_revenue_usd` / `count_of_transaction` END;
ALTER CONCEPT `transaction` ADD MEASURE `total_purchase_revenue_usd`;
ALTER CONCEPT `transaction` ADD MEASURE `count_of_transaction`;
ALTER CONCEPT `transaction` ADD MEASURE `average_order_value_usd`;


-- ---------------------------------------------------------------------
-- 4. Analytics queries
-- ---------------------------------------------------------------------

-- Daily active users and events per platform
SELECT `event_date`, `platform`,
       AGGREGATE(`measure.count_of_users`)  AS active_users,
       AGGREGATE(`measure.count_of_events`) AS events
FROM dtimbr.`event`
GROUP BY `event_date`, `platform`
ORDER BY `event_date`;

-- A simple funnel with FILTER clauses
SELECT `event_date`,
       AGGREGATE(`measure.count_of_users`) FILTER (WHERE `event_name` = 'view_item')   AS viewed_item,
       AGGREGATE(`measure.count_of_users`) FILTER (WHERE `event_name` = 'add_to_cart') AS added_to_cart,
       AGGREGATE(`measure.count_of_users`) FILTER (WHERE `event_name` = 'purchase')    AS purchased
FROM dtimbr.`event`
GROUP BY `event_date`;

-- Revenue KPIs
SELECT AGGREGATE(`measure.total_purchase_revenue_usd`) AS revenue_usd,
       AGGREGATE(`measure.count_of_transaction`)       AS transactions,
       AGGREGATE(`measure.average_order_value_usd`)    AS average_order_value
FROM dtimbr.`transaction`;

-- Top items by revenue
SELECT `item_name`, `item_category`,
       SUM(`quantity`)            AS units,
       SUM(`item_revenue_in_usd`) AS revenue_usd
FROM dtimbr.`item`
GROUP BY `item_name`, `item_category`
ORDER BY revenue_usd DESC
LIMIT 20;

-- Users by traffic source / medium
SELECT `source`, `medium`, COUNT(DISTINCT `user_id`) AS users
FROM dtimbr.`traffic_source`
GROUP BY `source`, `medium`
ORDER BY users DESC;

-- Users by country
SELECT `country`, COUNT(DISTINCT `user_id`) AS users
FROM dtimbr.`geo`
GROUP BY `country`
ORDER BY users DESC;


-- ---------------------------------------------------------------------
-- 5. Extend the model: relationships and logic concepts
-- ---------------------------------------------------------------------

-- Link transactions to user properties so revenue can be sliced by them
ALTER CONCEPT `transaction` ADD CONSTRAINT `purchased_by`
  FOREIGN KEY (`user_id`)
  REFERENCES `user_properties` (`user_id`)
  INVERSEOF `made_purchase`;

SELECT `purchased_by[user_properties].property_value` AS membership_tier,
       AGGREGATE(`measure.total_purchase_revenue_usd`) AS revenue_usd
FROM dtimbr.`transaction`
WHERE `purchased_by[user_properties].property_name` = 'membership_tier'
GROUP BY `purchased_by[user_properties].property_value`;

-- Business events as concepts
CREATE OR REPLACE CONCEPT `purchase_event`
  INHERITS (`event`)
  DESCRIPTION 'GA4 purchase events'
  FROM timbr.`event`
  WHERE `event_name` = 'purchase';

CREATE OR REPLACE CONCEPT `session_start_event`
  INHERITS (`event`)
  DESCRIPTION 'GA4 session start events'
  FROM timbr.`event`
  WHERE `event_name` = 'session_start';

SELECT `platform`, AGGREGATE(`measure.count_of_users`) AS purchasers
FROM dtimbr.`purchase_event`
GROUP BY `platform`;


-- ---------------------------------------------------------------------
-- 6. Cubes
-- ---------------------------------------------------------------------

CREATE OR REPLACE ONTOLOGY CUBE `engagement_cube` AS
SELECT `event_date`,
       `event_name`,
       `platform`,
       `measure.count_of_users`,
       `measure.count_of_events`
FROM dtimbr.`event`;

SELECT `event_name`, AGGREGATE(`measure.count_of_users`) AS users
FROM vtimbr.`engagement_cube`
WHERE `event_date` >= '20260101'   -- GA4 exports event_date as YYYYMMDD
GROUP BY `event_name`
ORDER BY users DESC;
