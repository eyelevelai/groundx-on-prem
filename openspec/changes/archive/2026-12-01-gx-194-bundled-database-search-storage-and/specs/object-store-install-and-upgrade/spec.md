## MODIFIED Requirements

### Requirement: AIStor operator sample values remove the cluster-wide pod webhook and certificate approval

`src/groundx/values/aistor/values.operator.yaml` and its byte-identical copy `helm/values/aistor/values.operator.yaml` SHALL set `global.operator.optOutAutomaticCertificates: true` and `operators.object-store.webhook.enabled: false` for the `aistor-operator` chart 6.0.0 from `https://helm.min.io/`. They SHALL place both enabled operators, through `operators.adminjob.affinity` and `operators.object-store.affinity`, with a required node affinity of two terms, `node In [eyelevel-cpu-only]` then `eyelevel_node In [eyelevel-cpu-only]`, plus the required `kubernetes.io/hostname` pod anti-affinity on `aistor.min.io/name In [<operator>-operator]` that the chart applies only when `affinity` is unset (`templates/deployment-operator.yaml` L54-L67). They SHALL set no `global.operator.nodeSelector`. Validated by `helm template` (helm v3.19.0) of the pulled chart, reading named fields only.

#### Scenario: GroundX operator values render no webhook and no certificate approval (finalize success)
- **GIVEN** `aistor-operator` 6.0.0 rendered into namespace `aistor` once with no values file and once with `values/aistor/values.operator.yaml`
- **WHEN** `helm template` runs both renders
- **THEN** the render without the file contains one `MutatingWebhookConfiguration` and five `ClusterRoleBinding`s, so the opt-outs are not chart defaults
- **AND** the render with the file contains no `MutatingWebhookConfiguration`, no `ClusterRoleBinding` whose name contains `certificate`, and two `ClusterRoleBinding`s in total
- **AND** every `Deployment` it renders has the two node affinity terms `[node]` and `[eyelevel_node]` with value `eyelevel-cpu-only`, a required `podAntiAffinity`, and no `nodeSelector`

#### Scenario: Operator values are byte-identical in both chart trees (finalize success)
- **WHEN** `cmp` compares `src/groundx/values/aistor/values.operator.yaml` with `helm/values/aistor/values.operator.yaml`
- **THEN** the files are identical

### Requirement: AIStor object store sample values reuse GroundX's default store hosts

`values/aistor/values.objectstore.yaml` (both trees, byte-identical) SHALL configure the `aistor-objectstore` chart 1.1.0 for a fresh install: `objectStore.name: minio-tenant`, `certificates.disableAutoCert: true`, one pool with one server and one volume, a pool `affinity` with a required node affinity of two terms, `node In [eyelevel-cpu-only]` then `eyelevel_node In [eyelevel-cpu-only]`, no pool `nodeSelector`, and root credentials read from an existing Secret named by `secrets.name` with `secrets.existingSecret: true`. The file SHALL contain no credentials. Named `minio-tenant` with TLS off, the store serves the hosts the GroundX chart already uses (`minio`, `minio-tenant-hl`), so GroundX needs no `file` settings.

#### Scenario: Fresh-install values render the store GroundX expects (finalize success)
- **GIVEN** `aistor-objectstore` 1.1.0 and `values/aistor/values.objectstore.yaml`
- **WHEN** `helm template` renders it into namespace `eyelevel`
- **THEN** exactly one `ObjectStore` is rendered, named `minio-tenant`, with `spec.certificates.disableAutoCert: true`, one pool, `servers: 1`, the two node affinity terms `[node]` and `[eyelevel_node]` with value `eyelevel-cpu-only`, and no pool `nodeSelector`
- **AND** `spec.configuration.name` names the existing credentials Secret
- **AND** the render contains no `Secret`, so no credentials come from the values file

#### Scenario: The well-known sample credentials are refused (reject before state)
- **GIVEN** the same values with `secrets.existingSecret=false`, `secrets.accessKey=minio`, and `secrets.secretKey=minio123`
- **WHEN** `helm template` runs
- **THEN** the render fails with the chart's "well-known weak pair" error and produces no `Secret` and no `ObjectStore`

#### Scenario: Object store values are byte-identical in both chart trees (finalize success)
- **WHEN** `cmp` compares the `src/groundx` and `helm` copies of `values/aistor/values.objectstore.yaml`
- **THEN** the files are identical

### Requirement: The upgrade example keeps the 0.2.7 tenant's volume and credentials

`values/aistor/values.objectstore.upgrade.yaml` (both trees, byte-identical) SHALL show the `aistor-objectstore` values for a tenant that was installed from GroundX's 0.2.7 sample values: object store `minio-tenant`, pool `minio-tenant-pool-0` with one server, one volume and `20Gi`, `certificates.disableAutoCert: true`, a pool `affinity` with the same two node affinity terms as the fresh-install file and no pool `nodeSelector`, and credentials from an existing Secret (`secrets.existingSecret: true`) whose name differs from the tenant-owned Secret `myminio-env-configuration`.

#### Scenario: Upgrade example renders against the existing volume (finalize success)
- **GIVEN** `aistor-objectstore` 1.1.0 and `values/aistor/values.objectstore.upgrade.yaml`
- **WHEN** `helm template` renders it into namespace `eyelevel`
- **THEN** one `ObjectStore` named `minio-tenant` is rendered with pool name `minio-tenant-pool-0`, `servers: 1`, `volumesPerServer: 1`, a `20Gi` volume claim, `disableAutoCert: true`, and the two node affinity terms `[node]` and `[eyelevel_node]`
- **AND** `spec.configuration.name` is set and is not `myminio-env-configuration`
- **AND** the render contains no `Secret`

#### Scenario: Upgrade example is byte-identical in both chart trees (finalize success)
- **WHEN** `cmp` compares the two copies
- **THEN** the files are identical
