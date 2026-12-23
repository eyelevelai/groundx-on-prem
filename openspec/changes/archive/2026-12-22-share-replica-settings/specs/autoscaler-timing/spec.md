## ADDED Requirements

### Requirement: Shared service replica settings
All services eligible for a chart HPA SHALL use one schema for replicas. Unknown settings SHALL fail validation. Service helpers SHALL retain existing defaults and metric selection.

#### Scenario: Per-service scaling
- **WHEN** an operator supplies replica overrides for any HPA target
- **THEN** the chart accepts the same fields for capacity, timing and metrics
- **AND** the worker shutdown minimum remains positive where required
- **AND** an omitted desired count uses the service default

#### Scenario: Fixed capacity
- **WHEN** a service disables its HPA and supplies a desired count
- **THEN** the Deployment uses that count and the chart omits its HPA
