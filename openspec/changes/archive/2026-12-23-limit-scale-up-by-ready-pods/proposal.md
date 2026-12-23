## Why

During sustained demand the autoscaler can repeatedly request pods while the scheduler has no space for earlier requests.

## What Changes

Render HPA_SCALE_UP on the Metrics Deployment for enabled services. Resolve the step from the first positive replica setting in min, desired, 1 order. Pass the HPA target with it.

## Capabilities

### New Capabilities

- ready-pod-scaling: Limit scale-up to one step beyond Ready capacity.

## Impact

Bursts may drain more slowly. The normal HPA maximum, cooldowns and scale-down policies still apply. Remove the Metrics setting to restore the original behavior.
