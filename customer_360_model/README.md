# Customer 360 Model

[← Back to the catalog](../README.md) · [SQL script](./sql/customer_360_model.sql) · [Example queries](./examples/example_queries.sql) · [Setup tutorial](./tutorial)

## Overview
The Customer 360 Model is designed to help organizations achieve a comprehensive view of their customers by integrating data across various touchpoints. This model captures key elements such as customer transactions, churn risk, and account information to provide a holistic understanding of each customer’s interactions and potential behaviors. By leveraging this model, organizations can better predict customer churn, understand customer value, and improve customer retention strategies.

## Key Concepts
- **Customer**: Represents the individual customers whose data is being tracked.
- **Churn Prediction**: Uses customer data to predict the likelihood of a customer churning.
- **Account Transactions**: Tracks the transactions linked to a customer's account.
- **Churn Risk Rating**: Provides a risk score indicating the likelihood of a customer churning.

## Customer 360 Diagram

![Attached Image of Model](./model.png)

The model in Timbr’s Ontology Explorer, which provides a graphical interface to easily view and manage the concepts, properties, and relationships of the business model.

## SQL Setup
To implement the Customer 360 Model in Timbr, simply run the SQL script found in the [SQL Folder](./sql). This script will create the necessary entities and relationships within your knowledge graph.

## Implementation Guide
For step-by-step instructions on setting up this model in Timbr, refer to the tutorial located in the [Tutorial Folder](./tutorial). It will guide you through the process of accessing Timbr, creating a new knowledge graph, and running the SQL script in the SQL editor.

## Example Queries
Ready-to-run examples live in [`examples/example_queries.sql`](./examples/example_queries.sql). They cover exploring the model through system tables, mapping your data, semantic queries that use relationships instead of JOINs, measures, logic concepts, views and cubes. See the [Timbr SQL reference](https://docs.timbr.ai/doc/docs/sql/) for the full syntax.

One 360-degree row per customer, assembled from four concepts without a single JOIN:

```sql
SELECT `customerid`, `gender`, `customer_age`,
       `has_account[customeraccount].income_thousands` AS income_thousands,
       `has_churn_info[churn_info].credit_score`       AS credit_score,
       `risk_of_churn[churnriskrating].churn_score_1`  AS churn_score
FROM dtimbr.`customer`;
```

High-value customers who are also at high churn risk, using a logic concept and a relationship filter:

```sql
SELECT `customerid`, `churn_score_1`, `churn_score_2`
FROM dtimbr.`churn_high_risk_rating`
WHERE `of_customer[customer].has_account[customeraccount].income_thousands` > 60;
```
