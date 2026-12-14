# backing-service-node-placement Specification

## Purpose
Defines how the shipped backing-service settings files and the `groundx-strimzi-kafka-cluster` prerequisite chart place their pods on nodes labelled `eyelevel_node` or `node`, and the `validate-helm.sh` check that fails when a settings file or Kafka chart render places pods any other way.
## Requirements
### Requirement: Shipped backing-service settings schedule on a node labelled eyelevel_node or node

Each of these settings files, in `src/groundx/values/` and in `helm/values/`, SHALL place its pods with a required node affinity of exactly two `nodeSelectorTerms`, the first matching `node In [<value>]` and the second matching `eyelevel_node In [<value>]`, the shape `groundx.renderAffinity` renders (`src/groundx/templates/_helpers/elements/affinity.tpl`). `<value>` is `eyelevel-cpu-only`, except `eyelevel-cpu` in the three Chainguard files. No `nodeSelector` mapping in these files SHALL remain.

| File | Field the pinned chart reads | Pinned chart checked |
|---|---|---|
| `percona/values.operator.yaml` | `affinity` | `pxc-operator` 1.20.1 |
| `percona/values.cluster.yaml` | `pxc.affinity.advanced`, `haproxy.affinity.advanced`, `proxysql.affinity.advanced` | `pxc-db` 1.20.0 |
| `opensearch/values.yaml` | `nodeAffinity` | `opensearch` 3.11.0 and 2.23.1 |
| `aistor/values.operator.yaml` | `operators.adminjob.affinity`, `operators.object-store.affinity` | `aistor-operator` 6.0.0 |
| `aistor/values.objectstore.yaml`, `aistor/values.objectstore.upgrade.yaml` | `objectStore.pools[0].affinity` | `aistor-objectstore` 1.1.0 |
| `s4/values.yaml` | `affinity` | S4 `charts/s4` at `v0.3.2` |
| `strimzi/values.yaml` | `affinity` | `strimzi-kafka-operator` 1.3.1 |
| `chainguard/values.minio.operator.yaml` | `operator.affinity` | MinIO `operator` 7.1.1 |
| `chainguard/values.minio.tenant.yaml` | `tenant.pools[0].affinity` | MinIO `tenant` 7.1.1 |
| `chainguard/values.strimzi.operator.yaml` | `affinity` | `strimzi-kafka-operator` 0.50.1 |

Where the new `affinity` value replaces a default pod anti-affinity the chart or operator would otherwise apply, the file SHALL carry that anti-affinity itself: a required `kubernetes.io/hostname` anti-affinity for each Percona component on the operator's default selector (`app.kubernetes.io/component: <pxc|haproxy|proxysql>`, `app.kubernetes.io/managed-by: percona-xtradb-cluster-operator`, `app.kubernetes.io/name: percona-xtradb-cluster`, `app.kubernetes.io/part-of: percona-xtradb-cluster`) with `matchLabelKeys: [app.kubernetes.io/instance]`, so on Kubernetes 1.31 or later the term selects only the pod's own cluster whatever the release is named (an older API server drops `matchLabelKeys`, so the term keeps a component's pods apart from that component's pods in every Percona cluster in the namespace), and on `aistor.min.io/name In [<adminjob|object-store>-operator]` for each AIStor operator. Every other key these files set today SHALL keep its value. Validated by `yq` on each file and by `helm template` (helm v3.19.0) of each pinned chart, reading named fields only and never printing the render.

Polarity: accept and enqueue (a node carrying either label with the shipped value is eligible) / reject before state (a node carrying neither label is never eligible, so the change widens no placement beyond the two labels).

#### Scenario: Each settings file carries the two-term rule and no node selector (accept and enqueue)
- **GIVEN** each file in the table, in both `src/groundx/values/` and `helm/values/`
- **WHEN** `yq` reads the field the table names
- **THEN** its `nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms` lists exactly `node=<value>` then `eyelevel_node=<value>`, one key per term
- **AND** no mapping anywhere in the file has a `nodeSelector` key

#### Scenario: Replaced anti-affinity is carried over (finalize success)
- **WHEN** `yq` reads `pxc`, `haproxy` and `proxysql` `affinity.advanced` in `percona/values.cluster.yaml` and `operators.adminjob` and `operators.object-store` `affinity` in `aistor/values.operator.yaml`
- **THEN** each carries a required `podAntiAffinity` term with `topologyKey: kubernetes.io/hostname` that selects that component's own pods
- **AND** each Percona term's `matchLabels` are the operator v1.20.0 default `component`, `managed-by`, `name` and `part-of`, with no fixed `instance`, and its `matchLabelKeys` is `[app.kubernetes.io/instance]`

#### Scenario: The pinned charts render the rule into the pod spec or custom resource (finalize success)
- **GIVEN** each file rendered by `helm template` against the pinned chart in the table, written to a file
- **WHEN** a script reads only placement fields from the render
- **THEN** every `Deployment`, `StatefulSet`, `PerconaXtraDBCluster` component, `ObjectStore` pool and `Tenant` pool the file places carries the two terms `[node]` and `[eyelevel_node]`
- **AND** no rendered object carries a `nodeSelector` with key `node`
- **AND** the AIStor operator Deployments, the MinIO operator Deployment and the OpenSearch StatefulSet still carry their `podAntiAffinity`

#### Scenario: Backward compatibility, a node labelled only node stays eligible (accept and enqueue)
- **GIVEN** a node labelled `node=eyelevel-cpu-only` and not `eyelevel_node`
- **WHEN** a pod placed by any file in the table is scheduled
- **THEN** the first term matches that node, so a cluster labelled before groundx-on-prem#34 keeps scheduling these pods after an upgrade

#### Scenario: A node with neither label is not eligible (reject before state)
- **GIVEN** a node with neither label
- **WHEN** a pod placed by any file in the table is scheduled
- **THEN** neither term matches and the scheduler does not place the pod there

### Requirement: Placement keys the pinned charts never read are removed, not converted

`percona/values.cluster.yaml` SHALL drop its top-level `nodeSelector`, `backup.nodeSelector`, `logcollector.nodeSelector` and `pmm.nodeSelector`, and `chainguard/values.minio.tenant.yaml` SHALL drop `tenant.nodeSelector`, in both trees. `pxc-db` 1.20.0 reads `nodeSelector` only under `pxc`, `haproxy` and `proxysql` (`templates/cluster.yaml` L210-L211, L346-L347, L470-L471), and MinIO `tenant` 7.1.1 reads `tenant.nodeSelector` only inside the KES block (`templates/tenant.yaml` L183-L184), which these settings never enable.

Polarity: skip unrelated repair path (removing a key the chart never reads changes no rendered object, so nothing else is reconfigured).

#### Scenario: Removing the unread keys leaves the render unchanged apart from placement (finalize success)
- **GIVEN** `pxc-db` 1.20.0 and MinIO `tenant` 7.1.1 rendered with the old and the new files
- **WHEN** the placement fields are read from both renders
- **THEN** the only placement change is the `pxc`/`haproxy` and pool `nodeSelector` replaced by the two-term affinity, and the tenant render contains no KES block in either case

### Requirement: The Kafka prerequisite chart schedules on either label and tolerates a taint on either key

`prereqs/kafka-cluster/templates/cluster.yaml`, in `src/groundx/` and in its byte-identical `helm/` mirror, SHALL render `spec.kafka.template.pod.affinity.nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms` as two terms, `node In [<.Values.node>]` then `eyelevel_node In [<.Values.node>]`, and `spec.kafka.template.pod.tolerations` as two entries, key `node` then key `eyelevel_node`, each with value `<.Values.node>` and effect `NoSchedule`, the order `groundx.renderTolerations` uses. `values.yaml` keeps `node: eyelevel-cpu-only`, so `--set node=<value>` keeps working. Validated by a case in the existing `src/groundx/prereqs/kafka-cluster/tests/cluster_test.yaml` (helm-unittest 1.1.2, helm v3.19.0).

Polarity: accept and enqueue (both terms and both tolerations take the chart's `node` value) / reject before state (no term or toleration hard-codes a value other than `.Values.node`).

#### Scenario: A non-default node value reaches both terms and both tolerations (accept and enqueue)
- **GIVEN** the chart rendered with `node: eyelevel-cpu-memory`
- **WHEN** the helm-unittest case reads the `Kafka` resource
- **THEN** `nodeSelectorTerms` equals exactly `[{node In [eyelevel-cpu-memory]}, {eyelevel_node In [eyelevel-cpu-memory]}]`
- **AND** `tolerations` equals exactly the `node` and `eyelevel_node` entries with value `eyelevel-cpu-memory` and effect `NoSchedule`

#### Scenario: Backward compatibility, an install on node-labelled nodes keeps working (accept and enqueue)
- **GIVEN** a cluster whose nodes carry only `node=eyelevel-cpu-only`, as the existing `live-strimzi-kind` and `strimzi-migration-kind` CI jobs label them
- **WHEN** chart 0.2.8 is installed, or a 0.1.1 or 0.2.7 install is upgraded to it
- **THEN** the first term matches and the Kafka pods schedule as before

### Requirement: The Helm check rejects a shipped setting or Kafka render that does not accept both node labels

`.build/bin/validate-helm.sh` SHALL carry one check section, an inline stdlib-Python heredoc that parses YAML with `yq -o=json`, which inspects every `*.yaml` under `src/groundx/values/` and `helm/values/` and the default `helm template` render of both `prereqs/kafka-cluster` copies, and exits non-zero when any of these holds:

- a `nodeSelector` mapping anywhere in a document has the key `node` or the key `eyelevel_node`, because `nodeSelector` keys are all required;
- a `nodeSelectorTerms` list uses either label key and lacks a pair of terms, one whose only expression is `eyelevel_node In` and one whose only expression is `node In`, with the same non-empty value set and no `matchFields`, because a term's expressions are all required and a node labelled only one key with the shipped value must match;
- either values tree holds zero `*.yaml` files, a file or render does not parse, `helm template` fails, or a render contains no `Kafka` resource.

It SHALL ignore keys that are not node-label selection: a top-level `node:` value key such as the Kafka chart's, `tolerations` entries, and a `nodeSelector` on another label. Before the real scan it SHALL run its classifier over fixtures it builds at check time (never files under a shipped path) and stop the gate if a known-bad fixture is accepted, a must-not-block fixture is rejected, or an empty values tree is not reported. Its non-zero exit SHALL stop `validate-helm.sh` (`set -euo pipefail`, no `|| true`).

Polarity: reject before state (a setting that accepts only one of the two labels stops the gate before anything is pushed) / accept and enqueue (the either-label shape and unrelated `node` keys pass).

Invariant: a shipped backing-service setting or Kafka chart render may restrict pod placement by node label only in a form that a node labelled only `eyelevel_node: <value>` satisfies and a node labelled only `node: <value>` also satisfies.

#### Scenario: Catches, one term that requires both labels (reject before state)
- **GIVEN** a `nodeSelectorTerms` list with a single term whose expressions are `node In [x]` and `eyelevel_node In [x]`
- **WHEN** the check classifies it
- **THEN** it reports a violation, because the token `eyelevel_node` is present but a node labelled only `eyelevel_node` does not match the term

#### Scenario: Catches, terms with different values or a NotIn term (reject before state)
- **GIVEN** a `nodeSelectorTerms` list with `node In [eyelevel-cpu]` and `eyelevel_node In [eyelevel-cpu-only]`, or with `node In [x]` and `eyelevel_node NotIn [x]`
- **WHEN** the check classifies it
- **THEN** it reports a violation, because both label keys are present but a node labelled only one of them with the shipped value does not match both terms

#### Scenario: Catches, a nodeSelector naming both keys (reject before state)
- **GIVEN** `nodeSelector: {node: x, eyelevel_node: x}`
- **WHEN** the check classifies it
- **THEN** it reports a violation

#### Scenario: Catches, placement only a node labelled eyelevel_node satisfies (reject before state)
- **GIVEN** a `nodeSelectorTerms` list whose only term is `eyelevel_node In [x]`, or `nodeSelector: {eyelevel_node: x}`
- **WHEN** the check classifies each
- **THEN** it reports a violation for each, because a node labelled only `node`, as clusters labelled before groundx-on-prem#34 are, does not match

#### Scenario: Must not block, the either-label terms and unrelated node keys (accept and enqueue)
- **GIVEN** a two-term list `[node]`, `[eyelevel_node]`, a top-level `node: eyelevel-cpu` value key, a `tolerations` entry with key `node`, and `nodeSelector: {kubernetes.io/arch: amd64}`
- **WHEN** the check classifies them
- **THEN** it reports no violation and the gate continues

#### Scenario: Positive control on the unfixed files (reject before state)
- **GIVEN** the check's Python extracted from `validate-helm.sh` and run with helm v3.19.0 against a `git archive` of `git merge-base HEAD origin/0.3.0` (the files before this change)
- **WHEN** it runs
- **THEN** it exits non-zero and lists 38 violations: 18 settings sites in each values tree and one default render of each Kafka chart copy

#### Scenario: Fail closed on an empty values tree (reject before state)
- **GIVEN** a root whose `src/groundx/values/` and `helm/values/` hold no `*.yaml` file
- **WHEN** the check runs
- **THEN** it exits non-zero and reports `inspected 0 values files` for each tree

#### Scenario: The fixed tree passes (finalize success)
- **WHEN** the check runs against the worktree after the change
- **THEN** it exits zero and reports the number of values files inspected and both Kafka renders

### Requirement: Mirrored copies stay byte-identical

Every settings file this change edits under `src/groundx/values/` SHALL be byte-identical to its `helm/values/` copy, and `src/groundx/prereqs/kafka-cluster/` SHALL match `helm/prereqs/kafka-cluster/` file for file apart from `tests/`, which exists only in the source tree.

Polarity: reject before state (a one-sided edit fails the check before review).

#### Scenario: Both trees match after the change (finalize success)
- **WHEN** `cmp` compares each edited settings file pair and `diff -r -x tests` compares the two Kafka chart directories
- **THEN** there is no difference

### Requirement: Install text states the label rule and the label fix for Pending pods

`docs/upgrades.md` SHALL carry a `## Bundled service node labels` section, listed in its table of contents. It SHALL state these facts: the shipped settings for Percona, OpenSearch, AIStor, S4, Strimzi and the Kafka chart from 0.2.8 schedule on a node labelled `eyelevel_node` or `node` with the value in the file; earlier settings and Kafka chart 0.2.7 accept only `node`, and chart 0.2.7 fixes that label name in its template; new installs use the shipped settings files and Kafka chart 0.2.8; clusters whose nodes still carry `node` need no action; and pods Pending on nodes labelled only `eyelevel_node` are fixed by keeping `eyelevel_node` and also labelling the nodes `node=<value>` with a `kubectl label nodes` command, in the release's namespace. `<value>` SHALL be the `node` value the Pending pod selects, read from that pod's scheduling fields only with `kubectl get pod <pod> -n <namespace> -o jsonpath='{.spec.nodeSelector}{"\n"}{.spec.affinity.nodeAffinity}'`; the section SHALL NOT use `helm get values`, which prints every computed value of the release, including database passwords and storage keys, and SHALL NOT name a fixed label pair. It SHALL say `--overwrite` is needed only when a node already carries a different `node` value, and that overwriting stops pods of releases selecting the old value from starting on that node. It SHALL say that a Chainguard install from settings files of release 0.2.9 or earlier selects two different `node` values, so one node cannot satisfy both with the label, and that those releases move to the new settings files when next upgraded. The section SHALL NOT document moving running releases to the new settings files (no `helm upgrade` command, no `helm list` version lookup, no carry-over list, no `--reuse-values` text), and SHALL NOT repeat the README's existing install commands. `README.md` SHALL carry a short `#### Bundled Service Node Labels` section, listed in its table of contents, directly after `#### Node Groups`, that states the either-label rule and Kafka chart 0.2.8 without commands and links `docs/upgrades.md#bundled-service-node-labels`. The sections SHALL require the facts, not wording.

`prereqs/kafka-cluster/README.md` (both copies) SHALL replace the Strimzi operator upgrade's `--set nodeSelector.node=eyelevel-cpu-only` with `-f helm/values/strimzi/values.yaml`, and its values table SHALL say the Kafka pods run on nodes labelled `eyelevel_node` or `node` with the `node` value. `docs/storage/minio-migration.md` SHALL say, beside its comparison with `helm/values/aistor/values.objectstore.upgrade.yaml`, that the example's pool placement accepts either label and may differ from the generated file.

Polarity: accept and enqueue (a node-labelled cluster is told it needs no action, and a Pending release is fixed by the label it selects) / reject before state (the section names no fixed label pair and no move procedure, so an operator is never given a value or an upgrade command the installed release does not use).

#### Scenario: The upgrade guide section states each fact (finalize success)
- **WHEN** the `## Bundled service node labels` section is extracted from `docs/upgrades.md`
- **THEN** it is non-empty and names `eyelevel_node`, `kubectl get pod`, `.spec.nodeSelector`, `.spec.affinity.nodeAffinity`, `kubectl label nodes`, `--overwrite`, `groundx-strimzi-kafka-cluster` and Chainguard
- **AND** it contains no fixed `node=eyelevel-cpu` label value
- **AND** the guide's table of contents links `#bundled-service-node-labels`

#### Scenario: The README points to the upgrade guide section (finalize success)
- **WHEN** the `#### Bundled Service Node Labels` section is extracted from `README.md`
- **THEN** it names `eyelevel_node` and `groundx-strimzi-kafka-cluster`, links `docs/upgrades.md#bundled-service-node-labels` and contains no code block
- **AND** the README table of contents links `#bundled-service-node-labels`

#### Scenario: Neither section carries a move procedure (reject before state)
- **WHEN** both sections are searched
- **THEN** it contains none of `helm get values`, `Moving to the new settings`, `helm upgrade`, `helm list`, `--reuse-values` or a line starting `helm install`

#### Scenario: No operator instruction selects by node alone (reject before state)
- **WHEN** `README.md`, `docs/` and both `prereqs/kafka-cluster/README.md` copies are searched for `nodeSelector.node`
- **THEN** there is no match

### Requirement: A live kind run proves both label schemes

Before the change is marked done, one local kind cluster definition (one control plane, two workers, one worker labelled) SHALL be run twice. Run 1 labels the worker only `eyelevel_node=eyelevel-cpu-only`; run 2 labels it only `node=eyelevel-cpu-only`. Each run installs, from this branch, the Percona operator and cluster, OpenSearch, the Strimzi operator and the Kafka chart 0.2.8, and waits until every pod is Ready. Run 1 first installs the Strimzi operator from the unfixed settings file and observes it stay Pending, then upgrades that release with the fixed file. Run 2 first installs the four services from the unfixed settings and the 0.2.7 chart, waits for Ready, then upgrades each release with a pinned `--version`, the fixed settings file or chart 0.2.8, and no `--reuse-values`. The commands, exit codes, pod status, pod node names and pod placement keys SHALL be saved under the workspace `.sdd-state/GX-194/live-proof/`, outside the service repo, with a `summary.json` and a `seeds.sha256` of every settings file and chart file the runs used. Rendered manifests and secrets SHALL never be written or printed. AIStor and the Chainguard MinIO files are proven by render and cited chart source only (licence and private registry).

Polarity: finalize success (every placed pod is Ready on the labelled worker) / finalize failure (the unfixed control stays Pending, so the run can fail).

#### Scenario: Run 1, a node labelled only eyelevel_node (finalize success)
- **GIVEN** the worker labelled only `eyelevel_node=eyelevel-cpu-only`
- **WHEN** the four services are installed from the fixed settings
- **THEN** every pod is Ready, and every pod whose spec carries a required node affinity runs on the labelled worker

#### Scenario: Run 1 control, the unfixed settings stay Pending (finalize failure)
- **GIVEN** the same worker and the Strimzi operator installed from the unfixed `strimzi/values.yaml`
- **WHEN** the run waits
- **THEN** the operator pod stays Pending with a `FailedScheduling` event naming node affinity or selector, and becomes Ready only after the release is upgraded with the fixed file

#### Scenario: Run 2, a legacy node-labelled cluster upgraded to the fixed settings (finalize success)
- **GIVEN** the worker labelled only `node=eyelevel-cpu-only` and the four services installed from the unfixed settings and chart 0.2.7, all Ready
- **WHEN** each release is upgraded with `--version` pinned, the fixed settings file or chart 0.2.8, and no `--reuse-values`
- **THEN** every placed pod is re-created, becomes Ready, and runs on the labelled worker

#### Scenario: The saved evidence matches the shipped files (reject before state)
- **WHEN** `seeds.sha256` is checked against the worktree
- **THEN** every listed file matches, so the evidence was produced by the files under review
