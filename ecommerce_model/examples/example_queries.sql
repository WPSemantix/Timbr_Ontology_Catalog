-- =====================================================================
--  E-commerce Model - Example Queries
--  Timbr Ontology Catalog: https://github.com/WPSemantix/Timbr_Ontology_Catalogs
--  SQL reference:          https://docs.timbr.ai/doc/docs/sql/
--
--  Prerequisites
--    1. Run ../sql/ecommerce_model.sql in your knowledge graph.
--    2. The model ships without data mappings. Section 2 shows how to map
--       your own tables; replace `shop`.`...` with your schema and tables.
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

-- The tag taxonomy: tag -> color / size / category -> red, large, dress, ...
SELECT derived_concept, base_concept
FROM timbr.SYS_INHERITANCE
WHERE base_concept IN ('tag', 'color', 'size', 'category');


-- ---------------------------------------------------------------------
-- 2. Map your data (template)
-- ---------------------------------------------------------------------

CREATE OR REPLACE MAPPING `map_order` INTO (`order`) AS
SELECT `order_id`      AS `order_id`,
       `customer_id`   AS `customer_id`,
       `product_id`    AS `product_id`,
       `units_sold`    AS `units_sold`,
       `currency`      AS `currency_buyer`
FROM `shop`.`orders`;

-- Many-to-many: products <-> tags from a bridge table
CREATE OR REPLACE MAPPING `map_product_has_tag` (
  CONSTRAINT `has_tag`    FOREIGN KEY (`tag_name`)   REFERENCES `tag` (`tag_name`),
  CONSTRAINT `of_product` FOREIGN KEY (`product_id`) REFERENCES `product` (`product_id`)
) AS
SELECT `product_id` AS `product_id`,
       `tag`        AS `tag_name`
FROM `shop`.`product_tags`;


-- ---------------------------------------------------------------------
-- 3. Measures
-- ---------------------------------------------------------------------

CREATE OR REPLACE MEASURE `total_units_sold` bigint
  DESCRIPTION = 'The total number of units sold'
  AS SELECT SUM(`units_sold`);
CREATE OR REPLACE MEASURE `count_of_order` bigint
  DESCRIPTION = 'The number of unique orders'
  AS SELECT COUNT(DISTINCT `order_id`);
ALTER CONCEPT `order` ADD MEASURE `total_units_sold`;
ALTER CONCEPT `order` ADD MEASURE `count_of_order`;

CREATE OR REPLACE MEASURE `average_merchant_rating` double
  DESCRIPTION = 'The average merchant rating'
  AS SELECT AVG(`merchant_rating`);
ALTER CONCEPT `merchant` ADD MEASURE `average_merchant_rating`;


-- ---------------------------------------------------------------------
-- 4. Semantic queries - relationships replace JOINs
-- ---------------------------------------------------------------------

-- Top merchants by units sold (order -> product -> merchant)
SELECT `includes_product[product].of_merchant[merchant].merchant_name` AS merchant_name,
       `includes_product[product].of_merchant[merchant].origin_country` AS merchant_country,
       AGGREGATE(`measure.total_units_sold`) AS units_sold,
       AGGREGATE(`measure.count_of_order`)   AS orders
FROM dtimbr.`order`
GROUP BY `includes_product[product].of_merchant[merchant].merchant_name`,
         `includes_product[product].of_merchant[merchant].origin_country`
ORDER BY units_sold DESC
LIMIT 20;

-- Discount depth: retail price vs. selling price, by merchant rating band
SELECT CASE WHEN `of_merchant[merchant].merchant_rating` >= 4.5 THEN 'top rated'
            WHEN `of_merchant[merchant].merchant_rating` >= 4.0 THEN 'good'
            ELSE 'other' END             AS merchant_band,
       AVG(`retail_price` - `price`)     AS avg_discount
FROM dtimbr.`product`
GROUP BY 1;

-- Express vs. standard shipping (order -> shipment)
SELECT `in_shipment[shipment].shipping_is_express` AS is_express,
       AGGREGATE(`measure.count_of_order`)         AS orders
FROM dtimbr.`order`
GROUP BY `in_shipment[shipment].shipping_is_express`;

-- What each customer bought (customer -> order -> product)
SELECT `customer_name`,
       `has_ordered[order].includes_product[product].title_orig` AS product_title,
       `has_ordered[order].units_sold`                           AS units
FROM dtimbr.`customer`
LIMIT 100;


-- ---------------------------------------------------------------------
-- 5. Logic concepts (the tag taxonomy at work)
-- ---------------------------------------------------------------------

-- Products per color; `color` and its children are logic concepts over `tag`
SELECT `tag_name` AS color,
       COUNT(DISTINCT `of_product[product].product_id`) AS products
FROM dtimbr.`color`
GROUP BY `tag_name`
ORDER BY products DESC;

-- Products tagged 'Summer' (the `summer` logic concept)
SELECT DISTINCT `of_product[product].title_orig` AS product_title,
                `of_product[product].price`      AS price
FROM dtimbr.`summer`;

-- Add your own rule: low stock
CREATE OR REPLACE CONCEPT `low_stock_inventory`
  INHERITS (`inventory`)
  FROM timbr.`inventory`
  WHERE `inventory_total` < 10;


-- ---------------------------------------------------------------------
-- 6. Views and cubes
-- ---------------------------------------------------------------------

CREATE OR REPLACE ONTOLOGY CUBE `sales_cube` AS
SELECT `currency_buyer`,
       `includes_product[product].product_color`                    AS product_color,
       `includes_product[product].of_merchant[merchant].merchant_name` AS merchant_name,
       `in_shipment[shipment].origin_country`                        AS ship_from_country,
       `measure.total_units_sold`,
       `measure.count_of_order`
FROM dtimbr.`order`;

SELECT `product_color`, AGGREGATE(`measure.total_units_sold`) AS units_sold
FROM vtimbr.`sales_cube`
GROUP BY `product_color`
ORDER BY units_sold DESC;
