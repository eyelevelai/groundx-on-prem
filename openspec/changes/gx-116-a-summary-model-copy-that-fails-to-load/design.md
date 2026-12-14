## Goals / Non-Goals

Goals: make a summary worker that exits 3 stay stopped so the pod's failure is visible to Kubernetes; keep every other exit restarting in place; warn 24 GB GPU operators before upgrade. Non-goals: any values key, template, image or schema change; chart defaults and sizing (GX-100); the model-load lock (GX-104, GX-114). See `proposal.md`.

## Decisions

1. **Invariant.** In every shipped rendering of the summary supervisord config, the worker program, and only the worker program, treats exit 3 as expected and every other exit as restartable. This is a mechanical edit at the template, its `helm/` mirror, the Terraform template and nine snapshot renderings, so the check is on the worker-program scope (every worker, not the first), not on the string appearing somewhere in the file.
2. **Mechanism.** `autorestart=unexpected` with `exitcodes=3` on the worker program. Exit 3 is then expected, so supervisord leaves the program EXITED; exit 1 or a crash is unexpected and restarts as before. `startsecs` is left at its default of 1 second: a model load runs far longer, so exit 3 after a load is never treated as a failed start. The monitor and health programs stay on `autorestart=true`, so the container's PID 1 keeps running and `celery_health` keeps answering, which is what lets the liveness check fail (it returns 503 per ai-server) and the kubelet restart the container. Liveness is `/alive` at `src/groundx/templates/app/inference.yaml:280-285` (initialDelay 30, failureThreshold 8, period 15).
3. **Snapshots.** Hand-patch the two lines on each summary worker program in `resources_test.yaml.snap` (all nine `summary-inference-supervisord-conf-map` blocks; `inference_test.yaml.snap` holds no worker lines, but its `supervisord-hash` pod annotation is a hash of the rendered ConfigMap, so its ten hash lines change too, which is also what rolls summary pods on upgrade). Verify with `.build/bin/validate-helm.sh`; never `helm unittest -u`, since the repo's own gate flags rewritten snapshots.
4. **Docs.** The warning and symptoms go inside the existing Summary GPU sizing section, next to the sentence that already says 0.48 does not fit 24 GB. The existing log-line text elsewhere in `docs/upgrades.md` (`model load failed; exiting worker`) stays true and unchanged. The text describes the behavior of a summary-inference image carrying the ai-server change; the default image tag follows the chart version.
5. **Rollout.** Ship the chart with or before the ai-server image, in one release: a new image with an old chart restarts exit 3 in place and hides the failure; a new chart with an old image changes nothing. `helm rollback` restores `autorestart=true`. The existing `The chart and its gate are unchanged` requirement belongs to the GX-100 change and its scenarios diff against `origin/0.2.8`; it would contradict this change after archive, so it is removed here in the `summary-inference-gpu-sizing` delta.

Producer contract shapes confirmed — see `contract.md` for the exit-status touchpoint (exit 3 = model load failed).

## Existing mechanisms

- Worker restart policy: the existing `autorestart` line on the worker program in `src/groundx/templates/resources/summary-supervisord-conf.yaml`; extended in place by two settings, no new mechanism.
- Terraform copy of the same config: `terraform/groundx-operator/modules/summary/supervisord.conf.tpl`, the existing parallel path, edited the same way and not removed; it serves the supported Terraform deployments.
- Mirror and snapshot gates: `verify_mirrors()` in `.build/bin/verify-storage-contract.py` and the helm-unittest comparison run by `.build/bin/validate-helm.sh` already catch template/mirror/snapshot drift; reused, no new scanner or test file.
- Liveness and readiness probes: existing `/alive` and `/health` probes in `src/groundx/templates/app/inference.yaml`; unchanged.
- Docs: extends the existing Summary GPU sizing section; no new section.
