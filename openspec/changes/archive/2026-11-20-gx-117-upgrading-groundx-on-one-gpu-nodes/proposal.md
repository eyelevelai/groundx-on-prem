## Why

A `helm upgrade` that changes a layout or ranker inference pod on a node with one GPU leaves the new pod `Pending` on `Insufficient nvidia.com/gpu` while the old pod holds the GPU, and the rollout never finishes (GX-117; seen on the validation EKS cluster on 2026-11-23, `kubectl rollout status` exited 1 after 580 s). The chart sets no update strategy by default, so Kubernetes starts the new pod first. The upgrade guide tells an operator to set `updateStrategy: Recreate` only for summary, under "Summary GPU sizing"; it says nothing for layout and ranker.

Benjamin Fletcher decided on GX-117 (2026-12-03) that the person deploying GroundX chooses the rollout strategy for each service from the capacity available and the downtime they accept, and that the chart does not select one. The chart already supports `updateStrategy: Recreate` for layout, ranker and summary.

## What Changes

- Add a "GPU inference upgrades" section to `docs/upgrades.md`, before "Summary GPU sizing". It states that the chart sets no update strategy by default, what stalls on one GPU, that the operator chooses the strategy per service (`updateStrategy: Recreate` for one pod and no spare GPU, with the downtime until the new pod has loaded its model; the default when there is spare capacity), and that `kubectl rollout status` is the completion check.
- Add the `gpu-inference-upgrade-guidance` spec for that section.
- No template, values, schema, test, snapshot or `helm/` mirror change.

## Capabilities

### New Capabilities

- `gpu-inference-upgrade-guidance`: the upgrade guide tells the operator to choose the rollout strategy for each GPU inference service.

### Modified Capabilities

None.

## Impact

- **Files:** `docs/upgrades.md`, and this change's OpenSpec files.
- **Blast radius:** none at runtime; documentation only.
- **Rollback:** revert the documentation commit.
- **Related changes:** `groundx-studio-harness` (`skills/groundx-on-prem/references`, the matching agent guidance) and the workspace record in `engineering-context`.
- **Open design questions:** none.
