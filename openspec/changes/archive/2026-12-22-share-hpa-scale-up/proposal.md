## Why

Services using the same autoscaler template need a common way to add capacity faster without removing workers sooner.

## What Changes

Add cluster.hpaUpCooldown in the shared autoscaler template. Preserve explicit service scale-up settings and every scale-down window.

## Capabilities

### New Capabilities
- `autoscaler-timing`: Shared scale-up timing with service overrides.

## Impact

More services can request CPU nodes during short bursts. No changes to metrics, worker concurrency or pod templates.
