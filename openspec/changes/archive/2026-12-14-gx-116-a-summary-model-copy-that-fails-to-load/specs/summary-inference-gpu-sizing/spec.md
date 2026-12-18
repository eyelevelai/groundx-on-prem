## ADDED Requirements

### Requirement: A summary worker that exits 3 stays stopped under supervisord

The worker program in the summary supervisord config SHALL set `autorestart=unexpected` and `exitcodes=3`, so a worker that exits with status 3 (the ai-server "model load failed" exit) stays stopped and a worker that exits with any other status is restarted in place. This SHALL hold in every shipped rendering of that config: `src/groundx/templates/resources/summary-supervisord-conf.yaml` (for every worker, not only the first), its byte-identical mirror `helm/templates/resources/summary-supervisord-conf.yaml`, and the Terraform template `terraform/groundx-operator/modules/summary/supervisord.conf.tpl`. The `celery_monitor` and `celery_health` programs SHALL keep `autorestart=true`. No values key, template or image setting SHALL be added.

#### Scenario: The worker program treats exit 3 as expected [finalize failure]
- **GIVEN** the summary supervisord template, its `helm/` mirror and the Terraform template
- **WHEN** each worker program is read
- **THEN** it contains `autorestart=unexpected` and `exitcodes=3`
- **AND** it does not contain `autorestart=true`, so a failed load is not restarted inside the pod

#### Scenario: The monitor and health programs keep restarting [skip unrelated repair path]
- **GIVEN** the same three files after the change
- **WHEN** the `celery_monitor` and `celery_health` programs are read
- **THEN** each still sets `autorestart=true` and neither sets `exitcodes`

#### Scenario: Only the worker changes, in every rendering (catches) [reject before state]
- **GIVEN** a rendering in which one summary worker still has `autorestart=true`, or the monitor or health program has `autorestart=unexpected`, or the `helm/` mirror differs from `src/groundx/templates`
- **WHEN** the checks and `.build/bin/validate-helm.sh` run
- **THEN** they exit non-zero

#### Scenario: Other exits still restart (backward compatibility) [accept and enqueue]
- **GIVEN** a summary-inference image that still exits 1 on a failed load, or any worker crash that is not exit 3
- **WHEN** supervisord sees the exit
- **THEN** it restarts the worker in place exactly as `autorestart=true` did
- **AND** `helm rollback` to the previous chart restores `autorestart=true` for the worker

### Requirement: Committed helm-unittest snapshots are patched by hand, not regenerated

`src/groundx/tests/__snapshot__/resources_test.yaml.snap` SHALL carry `autorestart=unexpected` and `exitcodes=3` on every summary worker program in its nine `summary-inference-supervisord-conf-map` renderings, with no other line changed. The snapshot SHALL NOT be regenerated with `helm unittest -u`. `.build/bin/validate-helm.sh`, run with the repo's pinned helm, SHALL pass, which proves the hand-patched lines match the rendered templates and that no snapshot was rewritten as a side effect.

#### Scenario: Every summary worker in the snapshot is patched [finalize success]
- **GIVEN** the snapshot after the change
- **WHEN** each program whose command is `summary.celery_inference.appSummary worker` is read
- **THEN** each has `autorestart=unexpected` and `exitcodes=3`
- **AND** the number of such programs equals the number of `exitcodes=3` lines in the file

#### Scenario: A stale or regenerated snapshot is caught [reject before state]
- **GIVEN** a snapshot block still at `autorestart=true`, or a snapshot rewritten by an unpinned helm or by `-u`
- **WHEN** `.build/bin/validate-helm.sh` runs
- **THEN** it exits non-zero

### Requirement: The upgrade guide warns 24 GB GPU installs before upgrade and shows what a failed load looks like

The Summary GPU sizing section of `docs/upgrades.md` SHALL warn, before upgrade, that on a 24 GB GPU the default `summary.inference.deviceUtilize` of 0.48 does not hold the model, that a summary worker whose model fails to load no longer retries with a larger share of the GPU, and that the operator must set the 24 GB values already in that section first. It SHALL state what an operator sees on a failed load: the pod's restart count rises, the pod reaches `CrashLoopBackOff`, the liveness check returns 503, and `kubectl logs <pod> --previous` shows `model load failed; exiting worker`. It SHALL warn that with `summary.inference.workers` above 1, one worker that cannot load makes each restart also stop the pod's workers that did load. It SHALL say a rolling update can stall behind such a pod. It SHALL add no heading, and SHALL NOT claim the behavior on a summary-inference image that lacks the ai-server change.

#### Scenario: The warning and the failed-load symptoms are present [finalize success]
- **WHEN** the Summary GPU sizing section is read
- **THEN** it contains `0.48`, `24 GB`, `CrashLoopBackOff`, `503`, `--previous` and `model load failed; exiting worker`
- **AND** it says to set the 24 GB values before upgrading
- **AND** it warns that with `summary.inference.workers` above 1 each restart also stops the workers that did load

#### Scenario: No new heading is added [skip unrelated repair path]
- **WHEN** the headings of `docs/upgrades.md` are compared with those before the change
- **THEN** none was added

## REMOVED Requirements

### Requirement: The chart and its gate are unchanged
**Reason**: It scoped the GX-100 change to README-only edits and diffs against `origin/0.2.8`. This change edits the chart, the `helm/` mirror, the Terraform template and a snapshot, so the requirement would contradict the ADDED requirements once archived.
**Migration**: None. The chart and snapshot behavior is now governed by "A summary worker that exits 3 stays stopped under supervisord" and "Committed helm-unittest snapshots are patched by hand, not regenerated"; `.build/bin/validate-helm.sh` remains the gate.
