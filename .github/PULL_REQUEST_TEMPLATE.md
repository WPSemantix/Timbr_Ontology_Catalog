## Summary

<!-- What does this PR change, and why? Link related issues, e.g. "Closes #12". -->

## Models affected

<!-- e.g. supply_chain_model, insurance_model -->

## Type of change

- [ ] New ontology
- [ ] Improvement to an existing ontology (concepts, relationships, measures, ...)
- [ ] Example queries
- [ ] Documentation only
- [ ] Bug fix

## Checklist

- [ ] The `sql/` script runs end to end in a fresh knowledge graph
- [ ] `VALIDATE ONTOLOGY` passes
- [ ] Root concepts have a `PRIMARY KEY` and `LABEL`; relationships declare `INVERSEOF`
- [ ] Views, cubes and measures use relationship traversal, not JOINs
- [ ] `model.png` updated if the structure changed
- [ ] Model `README.md` updated (and the root catalog table, for a new model)
- [ ] No credentials, connection strings or real personal data
- [ ] `CHANGELOG.md` updated under "Unreleased"

## Testing notes

<!-- Which Timbr version and datasource did you test with? Any queries you could not run? -->
