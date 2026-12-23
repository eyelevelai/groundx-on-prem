## Decision

Render each enabled service’s step and target under `metrics.scaleUp` in the shared `config.yaml`. Resolve the step from the first positive replica setting in min, desired, 1 order. Use the existing Metrics Deployment read permission. Bound the Celery AverageValue total by (Ready + step) times target. For Value, divide that bound by the Ready count because Kubernetes multiplies it back in. Leave demand below the bound unchanged. A failed readiness lookup must not authorize unlimited growth.

## Compatibility

Enable the paired behavior on Kubernetes 1.35 or newer, where per-direction tolerance is available. Allow small scale-up steps without changing scale-down tolerance. Upgrade or roll back the chart and Metrics image together. A Metrics image that reads only the previous environment variable ignores the YAML limits. The shared configuration checksum rolls Metrics and the GroundX API when a limit changes.
