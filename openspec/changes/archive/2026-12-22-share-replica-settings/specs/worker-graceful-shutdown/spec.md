## MODIFIED Requirements

### Requirement: Values schema accepts gracePeriod on ranker and summary inference replicas
`src/groundx/values.schema.json` and `helm/values.schema.json` SHALL accept `gracePeriod` as an integer with `minimum: 1` under `ranker.inference.replicas` and `summary.inference.replicas`, in the existing alphabetical property order. Workspace workers SHALL continue to accept a zero grace period. The two schema files SHALL stay byte-identical.

#### Scenario: Valid gracePeriod validates and renders (polarity: accept and enqueue)
- **WHEN** `ranker.inference.replicas.gracePeriod` is 120 and `summary.inference.replicas.gracePeriod` is 150
- **THEN** the chart validates and renders each Deployment with its own value

#### Scenario: A gracePeriod of zero is rejected before anything renders (polarity: reject before state)
- **WHEN** `ranker.inference.replicas.gracePeriod` or `summary.inference.replicas.gracePeriod` is 0
- **THEN** schema validation fails with a minimum error and no manifest is rendered

#### Scenario: Schema surfaces stay identical (polarity: finalize success)
- **WHEN** the two schema files are compared
- **THEN** they are byte-identical
