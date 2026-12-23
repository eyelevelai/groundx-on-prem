## MODIFIED Requirements

### Requirement: Values schema accepts gracePeriod on layout worker replicas
`src/groundx/values.schema.json` and `helm/values.schema.json` SHALL accept `gracePeriod` as an integer with `minimum: 1` under `layout.correct.replicas`, `layout.map.replicas`, `layout.ocr.replicas`, `layout.process.replicas`, `layout.save.replicas` and `layout.inference.replicas`. The layout API SHALL accept zero as specified by `api-graceful-shutdown`. The two schema files SHALL stay byte-identical.

#### Scenario: Valid gracePeriod renders on a worker block and on layout-inference (polarity: accept and enqueue)
- **WHEN** `layout.map.replicas.gracePeriod` is 120 and `layout.inference.replicas.gracePeriod` is 150
- **THEN** the chart validates and renders `layout-map` and `layout-inference` each with its own value

#### Scenario: A gracePeriod of zero is rejected before anything renders (polarity: reject before state)
- **WHEN** `layout.map.replicas.gracePeriod` is 0
- **THEN** schema validation fails with a minimum error and no manifest is rendered

#### Scenario: Schema surfaces stay identical (polarity: finalize success)
- **WHEN** the two schema files are compared
- **THEN** they are byte-identical
