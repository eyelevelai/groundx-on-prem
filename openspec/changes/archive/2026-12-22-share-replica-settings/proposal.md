## Why

The values schema rejects overrides that the autoscaling helpers already implement. Adding a setting requires editing multiple copies of the same object.

## What Changes

Define the replica settings once for all 28 HPA targets. Keep existing pod shutdown constraints and fixed services separate. No default values or templates change.

## Capabilities

### Modified Capabilities

- `autoscaler-timing` accepts consistent replica overrides across autoscaled services.
- `layout-worker-graceful-shutdown` and `worker-graceful-shutdown` specify the existing minimums for each workload.

## Impact

Both chart copies validate the same settings. Reverting the schema requires removing newly supported overrides first.
