# Google Analytics 4 Model

[← Back to the catalog](../README.md) · [SQL script](./sql/google_analytics_4_model.sql) · [Example queries](./examples/example_queries.sql) · [Setup tutorial](./tutorial)

## Overview
The Google Analytics 4 Model represents the core components used to analyze user interactions, transactions, and behavior across various digital platforms. This model is designed to help businesses track key data such as user engagement, traffic sources, and transaction details, providing a structured framework to gain insights into customer behavior and optimize digital performance.

## Key Concepts
- **Event**: Represents user interactions tracked across digital platforms, such as page views, clicks, or conversions.
- **Transaction**: Tracks purchase activities and order details across e-commerce platforms.
- **Traffic Source**: Captures the origin of users, such as organic search, paid ads, or referral sources.
- **User Properties**: Represents data about users, including demographics and behavior metrics.

## Google Analytics 4 Diagram

![Attached Image of Model](./model.png)

The model in Timbr’s Ontology Explorer, which provides a graphical interface to easily view and manage the concepts, properties, and relationships of the business model.

## SQL Setup
To implement the Google Analytics 4 Model in Timbr, simply run the SQL script found in the [SQL Folder](./sql). This script will create the necessary entities and relationships within your knowledge graph.

## Implementation Guide
For step-by-step instructions on setting up this model in Timbr, refer to the tutorial located in the [Tutorial Folder](./tutorial). It will guide you through the process of accessing Timbr, creating a new knowledge graph, and running the SQL script in the SQL editor.

## Example Queries
Ready-to-run examples live in [`examples/example_queries.sql`](./examples/example_queries.sql). They cover exploring the model through system tables, mapping your data, semantic queries that use relationships instead of JOINs, measures, logic concepts, views and cubes. See the [Timbr SQL reference](https://docs.timbr.ai/doc/docs/sql/) for the full syntax.

Define reusable measures once:

```sql
CREATE OR REPLACE MEASURE `count_of_users` bigint
  AS SELECT COUNT(DISTINCT `user_pseudo_id`);
ALTER CONCEPT `event` ADD MEASURE `count_of_users`;
```

Then build a funnel with `FILTER` clauses:

```sql
SELECT `event_date`,
       AGGREGATE(`measure.count_of_users`) FILTER (WHERE `event_name` = 'view_item')   AS viewed_item,
       AGGREGATE(`measure.count_of_users`) FILTER (WHERE `event_name` = 'add_to_cart') AS added_to_cart,
       AGGREGATE(`measure.count_of_users`) FILTER (WHERE `event_name` = 'purchase')    AS purchased
FROM dtimbr.`event`
GROUP BY `event_date`;
```
