# gpu-inference-upgrade-guidance Specification

## Purpose
TBD - created by archiving change gx-117-upgrading-groundx-on-one-gpu-nodes. Update Purpose after archive.
## Requirements
### Requirement: The upgrade guide tells the operator to choose the rollout strategy for GPU inference services

`docs/upgrades.md` SHALL carry a "GPU inference upgrades" section before "Summary GPU sizing". It SHALL state that the chart sets no update strategy by default, so Kubernetes starts the new pod of a changed layout, ranker or summary inference pod before it stops the old one. It SHALL state that with one GPU per pod and no spare GPU a new layout or ranker pod stays `Pending` on `Insufficient nvidia.com/gpu` until the Deployment is scaled to 0 and back to 1, and that a summary pod, which asks for no GPU, can start beside the old ones and fail to load its model. It SHALL tell the operator to choose the strategy for each service from the capacity available and the downtime they accept: `updateStrategy: Recreate` for one pod and no spare GPU, with the service unavailable until the new pod has loaded its model, or the default when there is spare capacity. It SHALL name `kubectl rollout status` as the completion check.

#### Scenario: One pod and no spare GPU (polarity: finalize success)

- **GIVEN** an operator with one layout inference pod and one GPU
- **WHEN** they read the section
- **THEN** it tells them to set `layout.inference.updateStrategy: Recreate`, says the service is unavailable until the new pod has loaded its model, and names `kubectl rollout status` as the check

#### Scenario: Spare capacity keeps the default (polarity: skip unrelated repair path)

- **GIVEN** an operator with a spare GPU
- **WHEN** they read the section
- **THEN** it tells them to keep the default, under which the old pod keeps serving while the new pod starts

#### Scenario: The chart is not said to choose a strategy (polarity: reject before state)

- **GIVEN** the section
- **WHEN** it is searched for `maxSurge` and `maxUnavailable`
- **THEN** neither appears, and it states that the chart sets no update strategy by default
