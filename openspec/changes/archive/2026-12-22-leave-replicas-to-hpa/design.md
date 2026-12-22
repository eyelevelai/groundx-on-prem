## Decision

Use the existing groundx.hpa registry in the API, Celery, Go and inference templates. Membership incorporates service overrides and excludes fixed services. The same rule applies on install and upgrade. Kubernetes starts a new target at one until the HPA applies its minimum. Disabling autoscaling returns control to replicas.desired.

## Migration

Helm 3 deletes a previously rendered count once. Check HPA health and available capacity before upgrading, then verify each minimum and readiness. A rollback to an older chart reapplies static counts.
