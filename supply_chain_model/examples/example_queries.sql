-- =====================================================================
--  Supply Chain Model - Example Queries
--  Timbr Ontology Catalog: https://github.com/WPSemantix/Timbr_Ontology_Catalogs
--  SQL reference:          https://docs.timbr.ai/doc/docs/sql/
--
--  Prerequisites
--    1. Run ../sql/supply_chain_model.sql in your knowledge graph.
--    2. The script ships with mappings to a `scdata_demo` MySQL schema.
--       Point the mappings at your own tables if you use different data.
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

-- All concepts and their descriptions
SELECT concept, description FROM timbr.SYS_CONCEPTS;

-- Every relationship, its target and its inverse
SELECT relationship_name, concept, target_concept, inverse_name, is_mtm
FROM timbr.SYS_RELATIONSHIPS;

-- The full definition of a concept
SHOW CREATE CONCEPT `order`;


-- ---------------------------------------------------------------------
-- 2. Semantic queries - relationships replace JOINs
-- ---------------------------------------------------------------------

-- Revenue, sales and order count per market and customer segment.
-- `of_customer[customer]` follows the order -> customer relationship.
SELECT `market`,
       `of_customer[customer].customer_segment` AS customer_segment,
       AGGREGATE(`measure.count_of_order`)       AS number_of_orders,
       AGGREGATE(`measure.total_sales`)          AS total_sales,
       AGGREGATE(`measure.total_revenue`)        AS total_revenue
FROM dtimbr.`order`
GROUP BY `market`, `of_customer[customer].customer_segment`
ORDER BY total_revenue DESC;

-- Multi-hop traversal: customer -> order -> product -> material -> supplier
SELECT DISTINCT
       `customer_name`,
       `made_order[order].includes_product[product].product_name`                     AS product_name,
       `made_order[order].includes_product[product].contains[material].material_name` AS material_name,
       `made_order[order].includes_product[product].contains[material].supplier_name` AS supplier_name
FROM dtimbr.`customer`
LIMIT 100;

-- Shipping performance per shipping mode.
-- Note: as defined in the model, `late_shipment_ratio` returns the share
-- of shipments that were NOT delivered late.
SELECT `shipping_mode`,
       AGGREGATE(`measure.count_of_shipment`)      AS shipments,
       AGGREGATE(`measure.count_of_late_shipment`) AS late_shipments,
       AGGREGATE(`measure.late_shipment_ratio`)    AS on_time_ratio
FROM dtimbr.`shipment`
GROUP BY `shipping_mode`;

-- Ad-hoc measure filters with FILTER (WHERE ...)
SELECT `order_year`,
       AGGREGATE(`measure.total_revenue`) FILTER (WHERE `market` = 'Europe') AS revenue_europe,
       AGGREGATE(`measure.total_revenue`) FILTER (WHERE `market` = 'USCA')   AS revenue_usca
FROM dtimbr.`order`
GROUP BY `order_year`
ORDER BY `order_year`;


-- ---------------------------------------------------------------------
-- 3. Logic concepts (business rules as concepts)
-- ---------------------------------------------------------------------

-- `europe_order` is defined as: order WHERE market = 'Europe'
SELECT `order_country`, AGGREGATE(`measure.total_sales`) AS total_sales
FROM dtimbr.`europe_order`
GROUP BY `order_country`
ORDER BY total_sales DESC;

-- Late shipments for corporate customers: a logic concept plus a traversal filter
SELECT `shipment_id`, `shipping_mode`, `real_days_for_shipment`, `scheduled_days_for_shipment`
FROM dtimbr.`late_delivery_shipment`
WHERE `of_customer[customer].customer_segment` = 'Corporate';

-- Add your own rule: high-risk shipments
CREATE OR REPLACE CONCEPT `high_risk_shipment`
  INHERITS (`shipment`)
  FROM timbr.`shipment`
  WHERE `late_delivery_risk` = 1 AND `shipping_mode` = 'Standard Class';


-- ---------------------------------------------------------------------
-- 4. Extend the model with a measure
-- ---------------------------------------------------------------------

CREATE OR REPLACE MEASURE `total_order_profit` double
  DESCRIPTION = 'The total profit of orders'
  AS SELECT SUM(`order_profit`);
ALTER CONCEPT `order` ADD MEASURE `total_order_profit`;

SELECT `includes_product[product].department` AS department,
       AGGREGATE(`measure.total_order_profit`) AS total_profit
FROM dtimbr.`order`
GROUP BY `includes_product[product].department`
ORDER BY total_profit DESC;


-- ---------------------------------------------------------------------
-- 5. Views and cubes
-- ---------------------------------------------------------------------

-- Query a cube that ships with the model
SELECT `customer_segment`,
       AGGREGATE(`measure.count_of_order`)    AS number_of_orders,
       AGGREGATE(`measure.total_revenue`)     AS total_revenue,
       AGGREGATE(`measure.late_shipment_ratio`) AS on_time_ratio
FROM vtimbr.`order_cube2`
GROUP BY `customer_segment`;

-- Create a view for inventory levels by plant
CREATE OR REPLACE ONTOLOGY VIEW `plant_inventory` AS
SELECT `plant_name`,
       `plant_country`,
       `shipped_to[inventory].inventory_name` AS inventory_name,
       `shipped_to[inventory].product_name`   AS product_name,
       `shipped_to[inventory].item_quantity`  AS item_quantity
FROM dtimbr.`plant`;

SELECT * FROM vtimbr.`plant_inventory` WHERE `item_quantity` < 10;


-- ---------------------------------------------------------------------
-- 6. Graph algorithms
-- ---------------------------------------------------------------------

-- Find communities of plants and the inventories they ship to
SELECT * FROM gtimbr.louvain(
  SELECT `plant_id`, `shipped_to[inventory].inventory_id`
  FROM dtimbr.`plant`
);


-- ---------------------------------------------------------------------
-- 7. Ontology readiness tests
-- ---------------------------------------------------------------------

CREATE OR REPLACE TESTSUITE supply_chain_checks DESCRIPTION 'Sanity checks for the supply chain graph';

ALTER TESTSUITE supply_chain_checks ADD TEST mappings_valid OPTIONS (
  assertion   = 'no_error',
  description = 'All mappings compile against their source tables.'
) AS VALIDATE MAPPINGS;

ALTER TESTSUITE supply_chain_checks ADD TEST has_orders OPTIONS (
  assertion   = 'scalar',
  operator    = '>',
  expected    = '0',
  description = 'The order concept returns data.'
) AS SELECT count(1) FROM dtimbr.`order`;
