# Extraction workers

## Workflow request limits

Set `requestLimit` on the workflow engine. A value of one lets one agent step
run at a time for that workflow across all workers. Other workflows can run
while a step waits. Workflows without a positive limit run as before.

For upgrades and rollbacks, choose a quiet window when limited workflows have finished and no new
submissions are expected during the rollout. If traffic is continuous, hold
those workflows, let active extractions finish and resume after all agent
workers are updated. If the old workers predate marked failure recovery,
replace all agent consumers together and drain marked recoveries before rollback.

By default, a step that waits four hours (14,400 seconds) for a slot reports an extraction failure. To
change that deadline, set `extract.agent.requestLimitWaitSeconds` in your
deployment values. The setting does not change the model execution timeout.

## Autoscaling

Helm sets `spec.replicas` only for services without a HorizontalPodAutoscaler
(HPA). For autoscaled services, set `replicas.min` for the capacity you need.
Kubernetes starts new Deployments at one pod until the HPA adjusts the count.

**First upgrade from a chart that set replica counts**. Helm 3 removes the
old count once. Each affected service can briefly drop to one pod. Upgrade
at low traffic, check that the HPAs are active first, and verify ready pods
recover to at least each minimum. Later upgrades leave the count alone.
Set `replicas.hpa: false` to use `replicas.desired` for one service.

All 28 autoscaled services share the same `replicas` settings. Use `min` and
`max` for capacity and `target` for the HPA metric target. The metrics service
reads `throughput` and the applicable `threshold`. Ranker inference uses
`ranker.inference.busyWindowSeconds` instead of a queue threshold.

On Kubernetes 1.35 and newer, the bundled Metrics service limits each HPA
recommendation to the Ready pod count plus `replicas.min`. If the minimum is
zero, it uses `replicas.desired` for the increment, then one if both are zero.
With six Ready pods and a minimum of six, a backlog can request up to twelve
pods. A seventh Ready pod raises the ceiling to thirteen. Pending pods do not
raise it. The HPA still applies its maximum and cooldowns.

Helm writes each service’s step and target to `metrics.scaleUp` in the shared
`config.yaml`. Changing a limit restarts Metrics and the GroundX API. Upgrade
or roll back the chart and Metrics image together. An older image ignores
these limits.

The chart sets scale-up tolerance to zero so a small increment can still take
effect. This requires the Kubernetes `HPAConfigurableTolerance` feature.
Prometheus reports the original metric values.

`replicas.gracePeriod` controls pod shutdown. APIs and extract and workspace
workers accept zero for immediate termination. Other autoscaled services
require at least one second.

Set `cluster.hpaUpCooldown` to change how quickly autoscaled services add pods.
For example, `30` sets the scale-up stabilization window and both policy periods
to 30 seconds. Shorter windows can add nodes for brief bursts. Pods still need
time to start.

Set `replicas.upCooldown` on any autoscaled service to override the cluster
setting for that service. Both settings accept whole seconds from 1 to 1800.
For example, `ranker.inference.replicas.upCooldown: 60` gives ranker inference
a 60-second interval while other services use the cluster interval.
Without either setting, scale-up uses the service cooldown (75 seconds by
default). These settings leave scale-down timing unchanged.
