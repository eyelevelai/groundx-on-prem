## Decision

The metric producer divides the broker queue depth by the configured threshold once. The HPA should divide that result by the target per pod. For 66 tasks, a threshold of 4 and a target of 1, the queue recommendation is 17 pods before stabilization, limits and other metrics. Throughput already accounts for ready replicas and keeps its Value target.

## Rollout

Render both charts, then observe queue depth and processing latency on a staging cluster before upgrading production. Use the normal Helm rollback if the smaller recommendation delays work. No worker restart is required by the HPA change.
