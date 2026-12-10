## ADDED Requirements

### Requirement: Existing EKS application image deployment

The hosted 0.3.0 application rollout SHALL use verified image digests and retain the deployed chart, sidecars, scaling and API availability settings. Configuration changes are limited to image transport, image caching and queue metrics. The rollout SHALL record source commits, prior and new digests, compatibility and runtime checks. It SHALL NOT publish a chart or GitHub release.

#### Scenario: Compatible applications are updated

- **GIVEN** the approved merged application and chart sources
- **WHEN** the compatible EKS application containers are updated
- **THEN** running digests match the recorded images, readiness and runtime checks pass, and the deployed chart and unrelated configuration remain unchanged

### Requirement: Unchanged extraction and RAG acceptance

Release verification SHALL run the configured extraction cases against unchanged source assets, expected answers and scoring rules in the deployment under acceptance, with deployed identities, service-boundary evidence and system monitoring. It SHALL retain supplied values and apply configured defaults only at save.

#### Scenario: Full deployed verification

- **GIVEN** the released application code on the existing hosted pipeline
- **WHEN** the registered extraction cases, defaults checks and normal RAG checks run
- **THEN** the report records each configured target, relationship result, retained field difference and any first failing boundary without changing expected behavior
