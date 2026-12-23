# autoscaler-timing Specification

## Purpose

Set a common scale-up interval without overriding explicit service timing or accelerating scale-down.

## Requirements

### Requirement: Shared autoscaler scale-up interval
The shared HPA template SHALL use the cluster scale-up interval unless a service sets its own scale-up interval.

#### Scenario: Independent scale-down and service overrides
- **GIVEN** a cluster scale-up interval of 30 seconds and a service override of 60 seconds
- **WHEN** the autoscalers render
- **THEN** the scale-up window and both scale-up policies use 30 seconds for services without overrides
- **AND** the explicit service uses 60 seconds
- **AND** all scale-down settings retain their previous values

### Requirement: Replica ownership
The chart SHALL omit spec.replicas exactly when the chart creates an HPA for the Deployment.

#### Scenario: An autoscaler changes the count during an upgrade
- **GIVEN** the current and next releases both omit the replica count for an autoscaled service
- **WHEN** Helm updates the Deployment
- **THEN** the upgrade leaves the live count under HPA control

#### Scenario: Fixed service or disabled autoscaler
- **WHEN** a Deployment has no chart HPA, including a per-service opt-out
- **THEN** the Deployment declares its configured desired count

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
