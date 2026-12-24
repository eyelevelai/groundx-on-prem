## Why

During sustained demand the autoscaler can repeatedly request pods while the scheduler has no space for earlier requests.

## What Changes

Render each enabled service’s step and target under `metrics.scaleUp` in the shared `config.yaml`. Resolve the step from the first positive replica setting in min, desired, 1 order.

## Capabilities

### New Capabilities

- ready-pod-scaling: Limit scale-up to one step beyond Ready capacity.

## Impact

Bursts may drain more slowly. The normal HPA maximum, cooldowns and scale-down policies still apply. Remove the Metrics setting to restore the original behavior.
