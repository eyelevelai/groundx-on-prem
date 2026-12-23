## Decision

Read upCooldown in the extraction agent helper, falling back to cooldown. Keep scale-down at twice cooldown. Reuse the existing HPA template and validate positive policy intervals up to 1800 seconds in both schemas. Other services keep their existing defaults.

## Rollback

Remove upCooldown and render again to restore the previous scaling policy.
