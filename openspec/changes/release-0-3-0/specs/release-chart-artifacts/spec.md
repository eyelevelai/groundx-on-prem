## ADDED Requirements

### Requirement: Complete 0.3.0 release

The 0.3.0 release SHALL publish matching source and mirror chart metadata only after every default application image is available for supported architectures and the existing chart gate passes. Release evidence SHALL identify source commits, image digests and package hashes.

#### Scenario: Published chart is installable

- **GIVEN** the approved merged application and chart sources
- **WHEN** the 0.3.0 chart is published
- **THEN** every default image resolves and the downloaded chart matches the recorded package digest

### Requirement: Unchanged extraction and RAG acceptance

Release verification SHALL run the configured extraction cases against unchanged source assets, expected answers and scoring rules in dev, with deployed identities, service-boundary evidence and system monitoring. It SHALL retain supplied values and apply configured defaults only at save.

#### Scenario: Full deployed verification

- **GIVEN** the released application code on the existing dev pipeline
- **WHEN** the registered extraction cases, defaults checks and normal RAG checks run
- **THEN** the report records each configured target, relationship result, retained field difference and any first failing boundary without changing expected behavior
