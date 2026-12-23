## Why

The shared autoscaler template accepts per-service scale-up timing, but the schema rejects overrides on 26 of the 28 targets.

## What Changes

Use one integer definition for the cluster scale-up default and every autoscaled service override. Keep each service's remaining replica settings.

## Capabilities

### Modified Capabilities
- `autoscaler-timing`: all HPA targets support the same scale-up override.

## Impact

The ranker API values declare the existing default of one. No effective defaults or deployed settings change. Ranker inference overrides now enforce the same 1 to 1800 second range as the cluster. Fixed services remain unchanged.
