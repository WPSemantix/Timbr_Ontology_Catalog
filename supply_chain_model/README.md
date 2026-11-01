# Supply Chain Model

[← Back to the catalog](../README.md) · [SQL script](./sql/supply_chain_model.sql) · [Example queries](./examples/example_queries.sql) · [Setup tutorial](./tutorial)

## Overview
The Supply Chain Model represents the key elements and relationships across orders, products, materials, shipments, plants, inventory, and customers. This model lets organizations analyze order flow, product mix, material costs, inventory, and shipping performance. It serves as a comprehensive framework for supply chain analytics and tracking end-to-end operations.

## Key Concepts
- **Order**: Commercial transactions with pricing, status, market, and dates.
- **Product**: Sellable items with category, department, and attributes.
- **Material**: Inputs used in products, including per-kg pricing and delivery times.
- **Shipment**: Delivery records with mode, dates, and late delivery risk.
- **Customer**: Buyers and segments connected to orders and shipments.
- **Inventory**: Stock locations, quantities, and product assignments.
- **Plant**: Production facilities and their shipped-to relationships.
- **Bill of Material**: Product composition with material ratios and quantities.

## Supply Chain Diagram

![Attached Image of Model](./model.png)

The model in Timbr’s Ontology Explorer provides a graphical interface to easily view and manage the concepts, properties, and relationships of the business model.

## SQL Setup
To implement the Supply Chain Model in Timbr, simply run the SQL script found in the [SQL Folder](./sql/supply_chain_model.sql). This script will create the necessary entities, relationships, measures, mappings, cubes, and views within your knowledge graph.

## Implementation Guide
For step-by-step instructions on setting up this model in Timbr, refer to the tutorial located in the [Tutorial Folder](./tutorial/how_to_setup_supply_chain_model.md). It will guide you through the process of accessing Timbr, creating a new knowledge graph, and running the SQL script in the SQL editor.

## Example Queries
Ready-to-run examples live in [`examples/example_queries.sql`](./examples/example_queries.sql). They cover exploring the model through system tables, mapping your data, semantic queries that use relationships instead of JOINs, measures, logic concepts, views and cubes. See the [Timbr SQL reference](https://docs.timbr.ai/doc/docs/sql/) for the full syntax.

Revenue by market and customer segment, using the `of_customer` relationship instead of a JOIN:

```sql
SELECT `market`,
       `of_customer[customer].customer_segment` AS customer_segment,
       AGGREGATE(`measure.count_of_order`)       AS number_of_orders,
       AGGREGATE(`measure.total_revenue`)        AS total_revenue
FROM dtimbr.`order`
GROUP BY `market`, `of_customer[customer].customer_segment`
ORDER BY total_revenue DESC;
```

Multi-hop traversal from customers to the suppliers of the materials in the products they bought:

```sql
SELECT DISTINCT `customer_name`,
       `made_order[order].includes_product[product].product_name`                     AS product_name,
       `made_order[order].includes_product[product].contains[material].supplier_name` AS supplier_name
FROM dtimbr.`customer`;
```
