## Why

An upgrade can scale down a busy Deployment when Helm reapplies its configured replica count over an autoscaler decision.

## What Changes

Omit spec.replicas for each Deployment targeted by a chart HPA. Keep the configured count everywhere else.

## Capabilities

### Modified Capabilities
- `autoscaler-timing`: preserve autoscaler decisions across upgrades.

## Impact

The first upgrade from explicit replica counts can briefly reduce capacity to one pod per autoscaled service. Schedule that transition for low demand.
