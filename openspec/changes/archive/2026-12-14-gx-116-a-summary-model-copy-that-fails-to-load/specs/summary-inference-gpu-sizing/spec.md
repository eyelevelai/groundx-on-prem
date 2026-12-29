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

The Summary GPU sizing section of `docs/upgrades.md` SHALL be a short pointer to the Summary GPU sizing section of `helm/README.md`. It SHALL warn, before upgrade, that a summary model that cannot start is no longer retried with a larger share of the GPU, and that on a 24 GB GPU the operator must set the 24 GB values from that section first, and that with `summary.inference.workers` above 1 one worker that cannot load restarts the whole container, including the workers that did load; it SHALL NOT repeat the sizing values. The Summary GPU sizing section of `helm/README.md` SHALL state that the default `summary.inference.deviceUtilize` of 0.48 does not hold the model on a 24 GB GPU, and what an operator sees on a failed load: the pod's restart count rises, the pod reaches `CrashLoopBackOff`, the liveness check returns 503, and `kubectl logs <pod> --previous` shows `model load failed; exiting worker`. It SHALL say to read the error above that line first, because the line follows any failed load, and point a file-lock error to `docs/upgrades.md`. For a GPU memory error it SHALL give the 24 GB values only for a single 24 GB GPU, and SHALL point an install whose pods already fit the GPU, such as the 48 GB defaults during a rolling update, to the `updateStrategy: Recreate` advice without changing its pod count. It SHALL warn that with `summary.inference.workers` above 1, one worker that cannot load makes each restart also stop the pod's workers that did load. It SHALL say a rolling update can stall behind such a pod. Neither file SHALL claim the behavior on a summary-inference image that lacks the ai-server change.

#### Scenario: The upgrade guide warns and points to the sizing section [finalize success]
- **WHEN** the Summary GPU sizing section of `docs/upgrades.md` is read
- **THEN** it contains `24 GB`, `CrashLoopBackOff` and a link to `helm/README.md#summary-gpu-sizing`
- **AND** it says to set the 24 GB values before upgrading and warns about `summary.inference.workers` above 1
- **AND** it does not contain `deviceUtilize: 0.9`

#### Scenario: The sizing section shows the failed-load symptoms [finalize success]
- **WHEN** the Summary GPU sizing section of `helm/README.md` is read
- **THEN** it contains `0.48`, `24 GB`, `CrashLoopBackOff`, `503`, `--previous` and `model load failed; exiting worker`
- **AND** it warns that with `summary.inference.workers` above 1 each restart also stops the workers that did load
- **AND** it limits the 24 GB values to a single 24 GB GPU and sends pods that already fit the GPU to the `updateStrategy: Recreate` advice

#### Scenario: The upgrade guide keeps its heading [skip unrelated repair path]
- **WHEN** the headings of `docs/upgrades.md` are compared with those before the change
- **THEN** `## Summary GPU sizing` is still present and none was added

## MODIFIED Requirements

### Requirement: README summary copy count matches the chart default

The `###### eyelevel-gpu-summary` section of `README.md` SHALL state the default number of `summary-inference` pods, equal to `summary.inference.replicas.desired` in `src/groundx/values.yaml` (two). It SHALL NOT say `deploys 1 pod`, and it does not name the values key, because settings belong in the sizing guide. The layout and ranker paragraphs, whose `deploys 1 pod` matches `layout.inference.replicas.desired` and `ranker.inference.replicas.desired`, SHALL stay unchanged.

#### Scenario: Copy count matches values.yaml [finalize success]
- **GIVEN** `src/groundx/values.yaml` sets `summary.inference.replicas.desired` to 2
- **WHEN** the `eyelevel-gpu-summary` section of `README.md` is read
- **THEN** it says the default setup runs two summary pods
- **AND** it does not contain `deploys 1 pod`

#### Scenario: Layout and ranker paragraphs are left alone [skip unrelated repair path]
- **WHEN** the change is applied
- **THEN** `README.md` still contains exactly two `deploys 1 pod` lines (the layout and ranker paragraphs)
- **AND** neither paragraph is edited

### Requirement: README states what the default summary values need

The `eyelevel-gpu-summary` section of `README.md` SHALL state the 48 GB default sizing and SHALL link `helm/README.md#summary-gpu-sizing` once for a 24 GB GPU or a different number of pods or workers. It SHALL NOT give sizing settings (`deviceUtilize`, `workers:`, `updateStrategy`), because tuning belongs in a guide, not in the README.

The Summary GPU sizing section of `helm/README.md` SHALL state that the default summary values are sized for an NVIDIA GPU with 48 GB of GPU memory, worded as "sized for", never as tested on 48 GB. It SHALL state that `summary-inference` does not request `nvidia.com/gpu` by default, so every copy scheduled to a node shares that node's GPU. It SHALL state the per-node GPU budget: on each summary GPU node, pods x `summary.inference.workers` x `summary.inference.deviceUtilize` must be at most 1, and with the defaults this is 2 x 1 x 0.48 = 0.96. The guide SHALL NOT keep the stale claim that summary uses 24 GB of GPU memory per worker. `src/groundx/README.md`, the chart source of `helm/README.md`, SHALL hold the same section.

#### Scenario: The README section links the guide and holds no sizing settings [finalize success]
- **WHEN** the `eyelevel-gpu-summary` section of `README.md` is read
- **THEN** it contains `48 GB` and one link to `helm/README.md#summary-gpu-sizing`
- **AND** it does not contain `deviceUtilize`, `workers:` or `updateStrategy`

#### Scenario: Default sizing and GPU-sharing facts are present [finalize success]
- **WHEN** the Summary GPU sizing section of `helm/README.md` is read
- **THEN** it contains `48 GB`, `nvidia.com/gpu`, `summary.inference.deviceUtilize`, `summary.inference.workers`, the `summary.inference.deviceUtilize` default from `values.yaml` (`0.48`), and the default budget `0.96`
- **AND** it does not contain `per worker` (the stale "24 GB of GPU memory per worker" claim)

### Requirement: README gives tested values for a 24 GB summary GPU

The Summary GPU sizing section of `helm/README.md` SHALL give the values for a single 24 GB summary GPU as a copy-pasteable `yaml` block: `summary.inference.replicas` `min`, `desired`, and `max` set to 1, `summary.inference.workers: 1`, `summary.inference.deviceUtilize` set to the value the GX-100 validation run proved loads on the first attempt, and `summary.inference.updateStrategy: Recreate`. It SHALL say these values are applied to a running install as an in-place `helm upgrade` with the values file passed by `-f`, and that Recreate stops the old copy before the new one starts, so summary is briefly unavailable during each upgrade that changes the summary pod. It SHALL state the tested scope: a dedicated summary GPU node, AWS `g5.2xlarge` (NVIDIA A10G) only, the summary-inference image tag and helm client version used in the run, and that other 24 GB cards (for example L4) are not covered.

Every value in that block and in the tested-scope sentence that comes from the validation run (`deviceUtilize`, image tag, helm client version, instance type) SHALL match the `readme_values` object recorded in the workspace change folder's `evidence/verify.json`. No `SPIKE_` placeholder text SHALL ship.

#### Scenario: 24 GB values match the validation evidence [finalize success]
- **GIVEN** `evidence/verify.json` records `readme_values` with `device_utilize`, `image_tag`, `helm_version`, and `instance_type`
- **WHEN** the Summary GPU sizing section of `helm/README.md` is read
- **THEN** it contains `deviceUtilize: <device_utilize>`, `<image_tag>`, `<helm_version>`, and `<instance_type>` verbatim
- **AND** it contains `updateStrategy: Recreate` and `helm upgrade`

#### Scenario: Unproven values are not shipped [reject before state]
- **GIVEN** `evidence/verify.json` is absent, or has no `readme_values`, or a value is missing from it
- **WHEN** the evidence check runs
- **THEN** it exits non-zero
- **AND** a guide that still contains `SPIKE_` fails the content check

### Requirement: README covers several summary GPU nodes and autoscaling

The Summary GPU sizing section of `helm/README.md` SHALL tell operators that with several summary GPU nodes, or with `cluster.hpa: true` and `summary.inference.replicas.max` above 1, copies can land on the same GPU; that they should add a GPU request through `summary.inference.resources` (`nvidia.com/gpu: 1`) or spread copies with `summary.inference.topologySpreadConstraints`; that `summary.inference.replicas.max` should stay at or below the number of copies the summary GPU nodes can hold; and that, because every copy mounts the one summary model volume claim, whose access mode, class and name default to `cluster.pvAccessMode`, `cluster.pvClass` and `summary-model-40gi` unless `summary.inference.pvc` overrides them (`src/groundx/templates/_helpers/app/summary-inference.tpl`, `groundx.summary.inference.pvc`), copies on more than one node need ReadWriteMany storage for that claim, set with `summary.inference.pvc.access: ReadWriteMany` and a ReadWriteMany class in `summary.inference.pvc.class`. The guide SHALL NOT tell operators to change `cluster.pvAccessMode` for this, because that re-specs every chart claim. It SHALL say that an existing claim cannot change its access mode, so an existing install also sets a new `summary.inference.pvc.name` and the model is downloaded again into the new claim; and that with ReadWriteOnce storage summary should stay on one node.

#### Scenario: Multi-node and HPA guidance is present [finalize success]
- **WHEN** the Summary GPU sizing section of `helm/README.md` is read
- **THEN** it names `cluster.hpa`, `summary.inference.replicas.max`, `summary.inference.resources`, and `summary.inference.topologySpreadConstraints`

#### Scenario: Several-nodes guidance states the model volume access-mode requirement [finalize success]
- **GIVEN** every summary copy mounts the one summary model volume claim, whose access mode and name come from `summary.inference.pvc` over the `cluster.pvAccessMode` and `summary-model-40gi` defaults
- **WHEN** the several-nodes paragraph of the guide is read
- **THEN** it says copies on more than one node need ReadWriteMany storage and names `summary.inference.pvc.access: ReadWriteMany`, `summary.inference.pvc.class`, and `summary.inference.pvc.name` (for an existing install)
- **AND** it says that with ReadWriteOnce storage summary stays on one node
- **AND** it does not contain `cluster.pvAccessMode: ReadWriteMany`

#### Scenario: Spreading copies across nodes without the storage caveat is caught [reject before state]
- **GIVEN** the several-nodes paragraph recommends spreading copies across nodes but does not state the ReadWriteMany requirement (the text at 043bfd0c)
- **WHEN** the access-mode check runs
- **THEN** the check exits non-zero

### Requirement: README recommends Recreate for the 48 GB defaults as derived advice

The Summary GPU sizing section of `helm/README.md` SHALL recommend `summary.inference.updateStrategy: Recreate` for the 48 GB defaults as a values setting, with the same brief-downtime tradeoff, and SHALL say this advice is derived from the rolling-update arithmetic (Kubernetes' default rolling update adds a copy before removing one, and 3 x 0.48 > 1) and from the 24 GB run without Recreate, not tested on a 48 GB GPU.

#### Scenario: Recreate advice for the defaults is labelled as untested on 48 GB [finalize success]
- **WHEN** the Summary GPU sizing section of `helm/README.md` is read
- **THEN** it recommends `Recreate` for the default values and states it was not tested on a 48 GB GPU
- **AND** it does not claim the defaults were tested on a 48 GB GPU

## REMOVED Requirements

### Requirement: The chart and its gate are unchanged
**Reason**: It scoped the GX-100 change to README-only edits and diffs against `origin/0.2.8`. This change edits the chart, the `helm/` mirror, the Terraform template and a snapshot, so the requirement would contradict the ADDED requirements once archived.
**Migration**: None. The chart and snapshot behavior is now governed by "A summary worker that exits 3 stays stopped under supervisord" and "Committed helm-unittest snapshots are patched by hand, not regenerated"; `.build/bin/validate-helm.sh` remains the gate.
