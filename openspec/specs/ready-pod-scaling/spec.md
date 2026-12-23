# ready-pod-scaling Specification

## Purpose
Keep Pending pods from increasing the next scale-up request while a service is waiting for capacity.

## Requirements
### Requirement: Bound scale-up by Ready capacity
The system SHALL limit each autoscaled service to one step above its Ready count using the first positive value among min, desired and one.

#### Scenario: Apply the service step
- **WHEN** the minimum is zero, desired is two, and another service has both set to zero
- **THEN** `metrics.scaleUp` in the shared `config.yaml` contains steps of two and one respectively, with each service's configured target

#### Scenario: Keep small scale-up steps effective
- **WHEN** Kubernetes 1.35 or newer runs the bundled Metrics service
- **THEN** each enabled HPA has zero scale-up tolerance and preserves its scale-down rules.
