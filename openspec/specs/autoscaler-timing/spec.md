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
