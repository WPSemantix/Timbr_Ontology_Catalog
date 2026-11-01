# FHIR Model

[← Back to the catalog](../README.md) · [SQL script](./sql/fhir_model.sql) · [Example queries](./examples/example_queries.sql) · [Setup tutorial](./tutorial)

## Overview
The FHIR Model (Fast Healthcare Interoperability Resources) is designed to represent healthcare data in a standardized way to enable easy exchange and integration across healthcare systems. This model captures key elements such as confirmed resources, vocabulary, and resource containers, facilitating the management and interoperability of healthcare information in compliance with FHIR standards.

## Key Concepts
- **Confirmed**: Represents resources that have been verified and confirmed.
- **Resource**: Represents healthcare-related data entities that are being exchanged.
- **Vocabulary**: Captures the standard terminologies used across healthcare systems to ensure consistent communication.
- **Resource Container**: Groups related resources for better organization and management.

## FHIR Diagram

![Attached Image of Model](./model.png)

The model in Timbr’s Ontology Explorer, which provides a graphical interface to easily view and manage the concepts, properties, and relationships of the business model.

## SQL Setup
To implement the FHIR Model in Timbr, simply run the SQL script found in the [SQL Folder](./sql). This script will create the necessary entities and relationships within your knowledge graph.

## Implementation Guide
For step-by-step instructions on setting up this model in Timbr, refer to the tutorial located in the [Tutorial Folder](./tutorial). It will guide you through the process of accessing Timbr, creating a new knowledge graph, and running the SQL script in the SQL editor.

## Example Queries
Ready-to-run examples live in [`examples/example_queries.sql`](./examples/example_queries.sql). They cover exploring the model through system tables, mapping your data, semantic queries that use relationships instead of JOINs, measures, logic concepts, views and cubes. See the [Timbr SQL reference](https://docs.timbr.ai/doc/docs/sql/) for the full syntax.

List the clinical resources that inherit from DomainResource:

```sql
SELECT derived_concept
FROM timbr.SYS_INHERITANCE
WHERE base_concept = 'domainresource';
```

After linking AllergyIntolerance to Patient, find patients with high-criticality allergies:

```sql
SELECT `resource_id`, `family_name`, `given_name`,
       COUNT(DISTINCT `has_allergy[allergyintolerance].resource_id`) AS high_criticality_allergies
FROM dtimbr.`patient`
WHERE `has_allergy[allergyintolerance].criticality` = 'high'
GROUP BY `resource_id`, `family_name`, `given_name`;
```
