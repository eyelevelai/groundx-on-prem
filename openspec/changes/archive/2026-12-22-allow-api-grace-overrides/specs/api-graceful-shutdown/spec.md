## MODIFIED Requirements

### Requirement: API pods default their grace period to timeout plus 30 seconds
The chart SHALL use each API's timeout plus 30 seconds for `terminationGracePeriodSeconds` unless `replicas.gracePeriod` is explicitly set on that API. Extract, layout, ranker, summary and workspace APIs SHALL accept the same nonnegative integer override. An idle API pod SHALL still stop immediately on SIGTERM.

#### Scenario: Derived default grace (polarity: finalize success)
- **WHEN** no grace overrides are configured
- **THEN** summary receives 270 seconds and each other API receives 150 seconds

#### Scenario: Explicit grace keeps precedence on extract and workspace (polarity: skip unrelated repair path; must not block)
- **WHEN** `extract.api.replicas.gracePeriod` is 60
- **THEN** `extract-api` renders `terminationGracePeriodSeconds: 60`

#### Scenario: Independent grace overrides
- **WHEN** layout, ranker and summary set different grace periods
- **THEN** each Deployment uses its own value and the other APIs keep their settings
- **AND** no Gunicorn timeout changes

#### Scenario: Grace follows an overridden timeout (polarity: finalize success; catches)
- **WHEN** layout.api.timeout is 200 without a grace override
- **THEN** layout-api receives 230 seconds

#### Scenario: Explicit zero
- **WHEN** an API sets replicas.gracePeriod to 0
- **THEN** the pod grace period is 0

#### Scenario: Unsupported grace override is still rejected (polarity: reject before state)
- **WHEN** the grace period is negative or not an integer
- **THEN** Helm rejects the values
