## ADDED Requirements

### Requirement: Replica ownership
The chart SHALL omit spec.replicas exactly when the chart creates an HPA for the Deployment.

#### Scenario: An autoscaler changes the count during an upgrade
- **GIVEN** the current and next releases both omit the replica count for an autoscaled service
- **WHEN** Helm updates the Deployment
- **THEN** the upgrade leaves the live count under HPA control

#### Scenario: Fixed service or disabled autoscaler
- **WHEN** a Deployment has no chart HPA, including a per-service opt-out
- **THEN** the Deployment declares its configured desired count
