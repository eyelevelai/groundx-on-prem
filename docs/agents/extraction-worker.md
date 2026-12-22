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
Disabling the HPA restores `replicas.desired`.

Set `cluster.hpaUpCooldown` to change how quickly autoscaled services add pods.
For example, `30` sets the scale-up stabilization window and both policy periods
to 30 seconds. Shorter windows can add nodes for brief bursts. Pods still need
time to start.

An explicit `ranker.inference.replicas.upCooldown` or
`extract.agent.replicas.upCooldown` overrides the cluster setting.
Without either setting, scale-up uses the service cooldown (75 seconds by
default). These scale-up settings leave scale-down timing unchanged.
