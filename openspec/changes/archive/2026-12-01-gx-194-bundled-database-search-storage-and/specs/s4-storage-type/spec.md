## MODIFIED Requirements

### Requirement: S4 sample values pin the tested release and keep S4 inside the cluster

`src/groundx/values/s4/values.yaml` and its byte-identical copy `helm/values/s4/values.yaml` SHALL configure the S4 chart (`charts/s4` at git tag `v0.3.2`, commit `797911cbaa1b44fcaecfdfe69145a6a904ef7463`, of `https://github.com/rh-aiservices-bu/s4`) with `image.tag: "0.3.2@sha256:48d1875da2eb087f6b52e01f3e97daa750962a347132230c27d35878c48ce16f"`, `image.pullPolicy: IfNotPresent`, `route.enabled: false`, `service.type: ClusterIP`, a pod `securityContext.fsGroup`, an `affinity` with a required node affinity of two terms, `node In [eyelevel-cpu-only]` then `eyelevel_node In [eyelevel-cpu-only]`, no `nodeSelector`, and S3 and web UI credentials that replace the chart defaults. Validated by `helm lint` and `helm template` (helm v3.19.0) of the cloned chart, reading named fields only.

#### Scenario: S4 values render the pinned, cluster-internal deployment (finalize success)
- **GIVEN** the S4 chart at `v0.3.2` and `values/s4/values.yaml`
- **WHEN** `helm lint` and `helm template` run
- **THEN** lint passes and the `Deployment` image is `quay.io/rh-aiservices-bu/s4:0.3.2@sha256:48d1875da2eb087f6b52e01f3e97daa750962a347132230c27d35878c48ce16f` with `imagePullPolicy: IfNotPresent`
- **AND** no object has an `apiVersion` in `route.openshift.io`
- **AND** the pod `securityContext.fsGroup` is set, the pod affinity carries the two node affinity terms `[node]` and `[eyelevel_node]` with value `eyelevel-cpu-only`, and the pod has no `nodeSelector`
- **AND** every `Service` is `ClusterIP`
- **AND** the readiness probe is `GET /api` on port 5000, the web UI port, which is the limit the README and S4 guide state for S4 health checks

#### Scenario: Chart default credentials are not rendered (reject before state)
- **WHEN** the same render's chart `Secret` is read
- **THEN** `AWS_ACCESS_KEY_ID` is not `s4admin`, `AWS_SECRET_ACCESS_KEY` is not `s4secret`, and `UI_USERNAME` and `UI_PASSWORD` are set

#### Scenario: Credentials from an existing Secret (finalize success)
- **GIVEN** the same values with `s3.existingSecret=s4-credentials`
- **WHEN** `helm template` runs
- **THEN** the chart renders no `Secret` and the container's `envFrom` reads Secret `s4-credentials`, which therefore must hold `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `UI_USERNAME`, and `UI_PASSWORD`

#### Scenario: S4 values are byte-identical in both chart trees (finalize success)
- **WHEN** `cmp` compares the two copies
- **THEN** the files are identical
