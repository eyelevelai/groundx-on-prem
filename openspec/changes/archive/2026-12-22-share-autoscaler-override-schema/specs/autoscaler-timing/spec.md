## ADDED Requirements

### Requirement: Shared scale-up setting validation
The cluster and every service targeted by a chart HPA SHALL accept the same scale-up interval in whole seconds from 1 through 1800.

#### Scenario: An individual service needs different timing
- **GIVEN** a cluster default and an override at replicas.upCooldown for an autoscaled service
- **WHEN** Helm renders the chart
- **THEN** that service uses its override for stabilization and both scale-up policy periods
- **AND** all other services retain their own timing and scale-down remains unchanged

#### Scenario: Invalid override
- **WHEN** a service supplies a non-integer interval or an interval outside the allowed range
- **THEN** Helm rejects the values
