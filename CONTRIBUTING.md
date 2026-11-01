# Contributing to the Timbr Ontology Catalog

Thanks for helping make the catalog better. Whether you are fixing a typo, improving an existing model, adding example queries or contributing a new industry ontology, this guide explains how.

By taking part you agree to follow our [Code of Conduct](./CODE_OF_CONDUCT.md).

## Ways to contribute

- **Report a problem** with a model: a script that fails, a wrong relationship, a missing concept. [Open a bug report](https://github.com/WPSemantix/Timbr_Ontology_Catalogs/issues/new/choose).
- **Propose a new ontology** for a domain we don't cover yet. [Open an ontology request](https://github.com/WPSemantix/Timbr_Ontology_Catalogs/issues/new/choose).
- **Improve an existing model**: add measures, logic concepts, descriptions, views or cubes.
- **Add example queries** to a model that doesn't have an `examples/` folder yet.
- **Improve the docs**: READMEs, tutorials and diagrams.

## Workflow

1. Fork the repository and create a branch from `main`:
   ```bash
   git checkout -b feature/<short-description>
   ```
2. Make your changes, following the conventions below.
3. Test the SQL in a Timbr environment (see [Testing your changes](#testing-your-changes)).
4. Open a pull request and fill in the template. Link any related issue.

Keep pull requests focused: one model or one topic per PR is easiest to review.

## Folder layout for a model

Every model lives in its own folder named `<domain>_model`:

```text
<domain>_model/
├── README.md                      # Required
├── model.png                      # Required: diagram exported from the Ontology Explorer
├── sql/<domain>_model.sql         # Required: the ontology DDL
├── examples/example_queries.sql   # Recommended
└── tutorial/how_to_setup_<domain>_model.md
```

When you add a new model, also add it to the catalog table in the root [README](./README.md) under the right industry.

## SQL conventions

Follow the [Timbr SQL reference](https://docs.timbr.ai/doc/docs/sql/) and these house rules:

- **Idempotent scripts.** Use `CREATE OR REPLACE` so a script can be re-run.
- **Order of statements.** Properties, then concepts (parents before children), relationships, calculated properties, measures, mappings, logic concepts, views, cubes.
- **Naming.** `snake_case` for everything. Concepts are singular nouns (`customer`, `sales_order`). Relationships read as verb phrases (`made_order`, `includes_product`) and always declare an `INVERSEOF` with a meaningful name.
- **Keys and labels.** Every root concept has a `PRIMARY KEY` and a `LABEL`.
- **Descriptions.** Give concepts, properties and measures a `DESCRIPTION`. It helps people and it helps LLMs.
- **No JOINs in views, cubes or measures.** Use relationship traversal (`relationship[concept].property`) instead.
- **Measures are attached.** After `CREATE MEASURE`, run `ALTER CONCEPT ... ADD MEASURE ...`.
- **No credentials or customer data.** Mappings in shared scripts must point at sample or placeholder schemas. Never commit passwords, connection strings, tokens or real personal data.

### Example query files

- Start with the standard header (model name, prerequisites, schemas used).
- Group queries into numbered sections: explore, map, measures, semantic queries, logic concepts, views and cubes, graph algorithms.
- Use only concepts, properties and relationships that exist in the model's `sql/` script, or that the file itself creates.
- Comment each query with the business question it answers.

## Testing your changes

Before opening a PR, please:

1. Create a fresh knowledge graph in Timbr and run the model's `sql/` script end to end.
2. Run `VALIDATE ONTOLOGY` and fix any errors.
3. Check the model in the Ontology Explorer and export an updated `model.png` if the structure changed.
4. If you changed or added example queries, run them against mapped sample data where possible, and say in the PR which ones you could not run.

## Commit messages

Write short, imperative commit messages, for example `Add churn measures to customer_360_model` or `Fix inverse relationship name in insurance_model`.

## Questions

Open a [discussion or issue](https://github.com/WPSemantix/Timbr_Ontology_Catalogs/issues), or contact [Timbr support](https://timbr.ai/support/).
