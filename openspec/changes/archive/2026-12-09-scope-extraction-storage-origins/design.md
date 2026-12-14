## Design

Read extraction-specific origins only in the extraction configuration template. Reuse the primary origin schema, validator and URL builder. Keep the existing store identity check for primary-origin inheritance and preserve the default render with no origins.

## Verification

Render a distinct extraction bucket with both lists and verify that extraction receives only its own aliases. Check both chart surfaces and the production release dry run.
