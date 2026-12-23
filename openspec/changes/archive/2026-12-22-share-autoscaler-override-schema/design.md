## Decision

Reference a single JSON Schema definition from the existing properties. Four workspace workers already reference the provision schema. Keep strict service-specific properties and all existing replica requirements. Set ranker.api.replicas.desired to its existing helper default of one in chart values so a standalone override satisfies the required desired field. The HPA template already resolves service override, cluster default and service cooldown in that order.

## Validation

Extend the existing render covering all chart HPAs. Check distinct overrides and invalid values locally, and compare the hosted server dry run with the complete production release including hooks. Rollback requires removing any newly configured overrides unsupported by the previous chart.
