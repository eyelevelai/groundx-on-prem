## Decision

Render HPA_SCALE_UP on the Metrics Deployment for enabled services. Resolve the step from the first positive replica setting in min, desired, 1 order. Pass the HPA target with it. Use the existing Metrics Deployment read permission. Bound the Celery AverageValue total by (Ready + step) times target. For Value, divide that bound by the Ready count because Kubernetes multiplies it back in. Leave demand below the bound unchanged. A failed readiness lookup must not authorize unlimited growth.

## Compatibility

Enable the paired behavior on Kubernetes 1.35 or newer, where per-direction tolerance is available. Allow small scale-up steps without changing scale-down tolerance. Deploy the compatible Metrics image before enabling its chart configuration. Revert the chart first.
