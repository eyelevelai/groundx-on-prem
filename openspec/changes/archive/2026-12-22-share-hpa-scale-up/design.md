## Decision

Resolve scale-up once in resources/hpa.yaml. A service replicas.upCooldown wins, followed by cluster.hpaUpCooldown and then the existing service calculation. Preserve the scale-down multipliers. Leave the existing extraction override valid for upgrades. The same source and mirror render checks cover both override levels.

## Rollback

Remove the cluster override to restore the previous defaults. Keep any existing service overrides.
