## Decision

Use one schema definition for the five API grace periods. Preserve the current template's explicit presence check, including zero. Keep the other replica properties and worker constraints unchanged. An override changes only the pod shutdown deadline.

## Validation

Exercise independent values through the existing API test. Compare defaults, timeout changes, invalid values, and full rendered resources including production hooks. No migration or running cluster change is needed.
