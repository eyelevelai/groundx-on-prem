The why and the scope are in `proposal.md`. This document records how the settings, the Kafka chart, the Helm check and the live proof are built. No ADR: every decision is a reversible settings or check change on the 0.3.0 line.

## Goals / Non-Goals

**Goals:**
- Every shipped backing-service setting, and the Kafka prerequisite chart, schedules on a node labelled `eyelevel_node: <value>` and still on a node labelled `node: <value>`.
- `validate-helm.sh` fails when a shipped setting or a Kafka chart render places pods in a form that a node labelled only `eyelevel_node` or a node labelled only `node` does not satisfy.
- The README and the Kafka chart README tell operators what to do on new, legacy and stuck clusters.
- A local kind run shows Percona, OpenSearch, Strimzi and Kafka Ready on each label scheme.

**Non-Goals:**
- GroundX chart templates, Terraform node groups, `terraform/groundx-operator/` and `monitoring/values.prometheus.yaml`.
- Tolerations on the backing-service settings (none carry any today).
- Packaging or publishing `groundx-strimzi-kafka-cluster` 0.2.8 (`src/build.sh` is a maintainer release step).
- Any CI workflow change (plan amendment P3).
- Pinning chart versions in the README install commands.

## Decisions

**Invariant.** A shipped backing-service setting or Kafka chart render may restrict pod placement by node label only in a form that a node labelled only `eyelevel_node: <value>` satisfies and a node labelled only `node: <value>` also satisfies. The Helm check tests both halves of this meaning, not the presence of either string: a single term that requires both labels, or a `nodeSelector` on either key, names a label key and still fails the invariant.

**Remediation invariant (2026-12-01, revised).** Remediation for Pending backing-service pods is the label rule only: keep `eyelevel_node` and add `node=<value the installed release selects>` (read from the Pending pod's own `.spec.nodeSelector` and `.spec.affinity.nodeAffinity` with `kubectl get pod`, never `helm get values`, which prints every computed value of the release, including database passwords and storage keys), in the release's namespace; the docs state what the new settings and Kafka chart 0.2.8 accept, that node-labelled clusters need no action, and the one old-Chainguard case where one node cannot carry both node values; moving running releases to the new settings files is not documented here and points to the normal upgrade guide (`docs/upgrades.md`).

This supersedes the earlier remediation invariant of the same date, which also required a README procedure for moving running releases to the new settings files (pin `--version` from `helm list`, carry over edits to the old settings file and the operator's other install values, drop any old `nodeSelector` on `node`, never `--reuse-values`). Each review round found another install that procedure missed: a node value set with `--set` and dropped, Kafka `cluster.version`/`cluster.metaVersion` pins from 0.1.x, the pool name of an AIStor store migrated from MinIO, settings files with more than one placement rule, and the Chainguard ordering. The procedure was cut rather than extended; the label rule needs only the release's own selected value, so it does not depend on how the release was installed.

### 1. One shape everywhere: required node affinity with two terms

Each setting and the Kafka template use `nodeAffinity.requiredDuringSchedulingIgnoredDuringExecution.nodeSelectorTerms` with two terms, `node In [<value>]` then `eyelevel_node In [<value>]`. This is the shape `groundx.renderAffinity` already renders for GroundX's own pods (`src/groundx/templates/_helpers/elements/affinity.tpl` L12-L20 @834e84fa), including the term order. Kubernetes ORs `nodeSelectorTerms` and ANDs the expressions inside one term, so a node with either label matches and a node with neither does not.

Alternatives considered:
- *Only document relabelling in the README* (the ticket allows it): new installs that follow the README's own label instructions would still stay Pending. Rejected.
- *`nodeSelector: {eyelevel_node: <value>}`*: breaks every cluster still labelled `node`. Rejected (no-break constraint).
- *Preferred affinity*: does not restrict placement, so backing services could land on GPU nodes. Rejected.

### 2. Where each setting puts the rule, and what it must carry over

Verified on 2026-12-01 by rendering the old and prototype settings with helm v3.19.0 against each pinned chart pulled to a scratch directory, reading only placement fields from renders written to files. Every render exited 0. In the new renders every placed object carried the two terms `[node]`, `[eyelevel_node]` and no `nodeSelector` with key `node`; in the old renders every placed object carried `nodeSelector` key `node`.

| Setting | Field | What else the file must carry, and why |
|---|---|---|
| `percona/values.operator.yaml` | `affinity` | Nothing. `pxc-operator` 1.20.1 has `affinity: {}` by default (`values.yaml` L57). |
| `percona/values.cluster.yaml` | `pxc`, `haproxy`, `proxysql` `.affinity.advanced` | A required `kubernetes.io/hostname` pod anti-affinity per component. When `advanced` is set, operator v1.20.0 clears `antiAffinityTopologyKey` (`pkg/apis/pxc/v1/pxc_types.go` L1801-L1812 @v1.20.0) and returns `advanced` as the whole affinity (`pkg/pxc/statefulset.go` L164-L191 @v1.20.0), so the default hostname anti-affinity disappears unless the file restates it. Its selector is the operator default, `app.kubernetes.io/component: <component>`, `app.kubernetes.io/instance: <cluster name>`, `app.kubernetes.io/managed-by: percona-xtradb-cluster-operator`, `app.kubernetes.io/name` and `app.kubernetes.io/part-of: percona-xtradb-cluster` (`pkg/naming/labels.go` L43-L71 @v1.20.0). The file sets `instance: db-cluster`, the cluster name pxc-db 1.20.0 renders for the README's `helm install db-cluster` with this file's `nameOverride: db-cluster`. |
| `opensearch/values.yaml` | `nodeAffinity` | Nothing. The chart renders `antiAffinity: soft` beside `nodeAffinity` (`templates/statefulset.yaml` L108-L156 in 3.11.0, L103-L151 in 2.23.1), and the render kept it. |
| `aistor/values.operator.yaml` | `operators.adminjob.affinity`, `operators.object-store.affinity` | A required hostname anti-affinity on `aistor.min.io/name In [<operator>-operator]`. The chart applies that default only when `affinity` is unset (`templates/deployment-operator.yaml` L54-L67, chart 6.0.0). `global.operator.nodeSelector` is removed; `optOutAutomaticCertificates` and the disabled webhook stay. |
| `aistor/values.objectstore.yaml`, `.upgrade.yaml` | `objectStore.pools[0].affinity` | Nothing. `pools` is a list, so the file's pool replaces the chart default entirely (`templates/object-store.yaml` L106-L114, chart 1.1.0). |
| `s4/values.yaml` | `affinity` | Nothing. Default `affinity: {}` (`charts/s4/values.yaml` L250 @797911cb). |
| `strimzi/values.yaml` | `affinity` | Nothing. Default `affinity: {}` (chart 1.3.1 `values.yaml` L40). |
| `chainguard/values.minio.operator.yaml` | `operator.affinity` | Nothing. The chart default `operator.affinity.podAntiAffinity` (`values.yaml` L155-L164, chart 7.1.1) is a map, so Helm merges the file's `nodeAffinity` into it; the render kept the anti-affinity. |
| `chainguard/values.minio.tenant.yaml` | `tenant.pools[0].affinity` | Nothing. |
| `chainguard/values.strimzi.operator.yaml` | `affinity` | Nothing. Default `affinity: {}` (chart 0.50.1 `values.yaml` L40). |

`chainguard/values.strimzi.cluster.yaml` and `prereqs/kafka-cluster/values.yaml` keep `node:`; it is the Kafka chart's value name, not a label key.

**Percona instance label.** The Percona anti-affinity names `app.kubernetes.io/instance: db-cluster`, which matches only a release installed as `db-cluster` (pxc-db 1.20.0 names the cluster `<release>-db-cluster` for other release names, `templates/_helpers.tpl` L14-L25); a release under another name must set that label to its own cluster name; otherwise its own pods are not kept apart and they avoid the `db-cluster` pods instead.

### 3. Unread placement keys are removed

`pxc-db` 1.20.0 reads `nodeSelector` only under `pxc`, `haproxy` and `proxysql` (`templates/cluster.yaml` L210-L211, L346-L347, L470-L471), so the top-level, `backup`, `logcollector` and `pmm` `nodeSelector` keys are removed. MinIO `tenant` 7.1.1 reads `tenant.nodeSelector` only in the KES block (`templates/tenant.yaml` L183-L184), which these settings never enable and whose affinity is hard-coded empty, so it is removed too. Converting them would add rules nothing reads.

### 4. Kafka prerequisite chart

Both copies of `prereqs/kafka-cluster/templates/cluster.yaml` gain the `eyelevel_node` term after the `node` term, and an `eyelevel_node` toleration after the `node` toleration, both taking `{{ .Values.node }}`. The `node` toleration stays because Terraform taints GPU groups with key `eyelevel_node` and older clusters may still taint with `node`; tolerating both matches `groundx.renderTolerations` (`src/groundx/templates/_helpers/elements/tolerations.tpl` L9-L16 @834e84fa). The chart moves from 0.2.7 to 0.2.8 in both `Chart.yaml` files and both README install examples. The runbook's "chart `0.2.7`" becomes "chart `0.2.7` or later", and its Strimzi operator upgrade command replaces `--set replicas=1 --set nodeSelector.node=eyelevel-cpu-only` with `-f helm/values/strimzi/values.yaml`, which sets the same replica count and the either-label rule. The existing `live-strimzi-kind` and `strimzi-migration-kind` CI jobs label nodes `node` (`.github/workflows/helm-tests.yml` L92-L93, L198-L199 @834e84fa) and install or upgrade to this chart, so CI keeps covering the legacy label without a workflow change.

### 5. The Helm check is one inline section of `validate-helm.sh`

Following the approved plan, the check is a single section of `.build/bin/validate-helm.sh`, not a separate script with its own test file: `"${PY}" - . <<'NODE_PLACEMENT'` followed by a stdlib-Python body that parses with `yq ea -o=json '[.]'`, the pattern the script already uses for its other inline checks (L227, L468 @834e84fa). The section's position is after "Verifying storage contract", and `usage()` gains one line for it.

The inline form meets every requirement the guard must satisfy, so no separate script is needed. A prototype of the body was run on 2026-12-01 with helm v3.19.0 and yq v4.53.2:
- **Rules.** A `nodeSelector` mapping with key `node` or key `eyelevel_node` fails, because every `nodeSelector` key is required. A `nodeSelectorTerms` list that uses either label key fails unless it has a term whose only expression is `eyelevel_node In` and a term whose only expression is `node In`, with the same non-empty value set. Top-level `node:` keys, `tolerations` and a `nodeSelector` on another label are not node-label placement and pass.
- **Both trees and both renders.** It reads every `*.yaml` under `src/groundx/values/` and `helm/values/` (46 files on the fixed prototype tree) and the default `helm template` of both `prereqs/kafka-cluster` copies.
- **Fail closed.** Zero `*.yaml` files in either tree, a parse error, a `helm template` failure, a missing `helm` or `yq`, or a render with no `Kafka` resource all exit non-zero with the reason. A bare command line under the script's `set -euo pipefail` stops the gate.
- **Known-bad and must-not-block cases, every run.** Before the real scan the body classifies fixtures it builds in memory or in a `tempfile` directory: eight that must be rejected (a node-only pool `nodeSelector`, a `nodeSelector` naming both keys, an `eyelevel_node`-only `nodeSelector`, a single `node` term, a single `eyelevel_node` term, one term requiring both labels, two terms with different values, a `NotIn` term), two that must pass (the either-label terms; a top-level `node:` key with a `node` toleration and a `nodeSelector` on `kubernetes.io/arch`), and an empty values tree that must be reported. A classifier regression stops the gate before the scan. In the prototype, deleting the "without `node`" condition made the self-test stop with "one term requiring both labels must be rejected". No fixture file is added under a shipped path.
- **Positive control on the unfixed files.** The body takes the repository root as its first argument, so a task check extracts it from `validate-helm.sh` with `sed` between the `<<'NODE_PLACEMENT'` line and the closing `NODE_PLACEMENT` line, and runs it against a `git archive` of `git merge-base HEAD origin/0.3.0`. The prototype reported exactly 38 violations there (18 settings sites per tree, one per Kafka render) and exited 1; on the prototype fixed tree it exited 0.

The repository's own convention for new chart checks (`.build/bin/<name>.py` plus `.build/tests/test_<name>.py`, `openspec/config.yaml` GX-22 notes) was weighed and not used: the plan chose the smaller inline form for guard-surface proportionality, and the in-section self-test gives the same known-bad and must-not-block coverage on every gate run.

### 6. Customer text

`README.md` gets a short `#### Bundled Service Node Labels` section after `#### Node Groups`, with a table-of-contents entry. It states the facts the spec lists and gives two commands: `kubectl get pod <pod> -n <namespace> -o jsonpath=...` reading only the Pending pod's `nodeSelector` and node affinity to find the `node` value it selects, and `kubectl label nodes <node> node=<value>` (remediation invariant above). It gives no `helm upgrade` command; moving running releases to the new settings files links `docs/upgrades.md`. It adds no `helm install` line, so the README install blocks the harness scan locates by their first line stay unique. The section requires facts, not wording; the builder writes plain sentences a first-time installer can follow. The Kafka chart README values table says the pods run on nodes labelled `eyelevel_node` or `node` with this value. `docs/storage/minio-migration.md` L140 gains one sentence: the example's pool placement accepts either label, so it may differ from the generated file in that one place.

### 7. Rollout, restarts and blast radius

No GroundX-hosted environment (dev, staging, prod) installs these settings; they reach a customer or validation cluster only when its operator runs `helm install` or `helm upgrade` with them, or installs Kafka chart 0.2.8 once it is published. Order between services does not matter: each release is independent and the new rule accepts every node the old one did.

Each upgrade changes the pod template, so each service's pod is re-created. All shipped services run one replica, so each is unavailable while its pod restarts:
- **S4** (the gap the proposal left open): `charts/s4` v0.3.2 is a Deployment with `strategy: Recreate` (`templates/deployment.yaml` L16-L17 @797911cb) and supports one replica only because of its SQLite backend (`values.yaml` L4-L5). Kubernetes deletes the old pod before it starts the new one, so the two pods never share the volume, and S4 is unavailable from the old pod's termination until the new pod is Ready. The new pod can use any node the old one could, so it reaches the same volume.
- **AIStor operators** use `strategy: Recreate` (`templates/deployment-operator.yaml` L34-L35, chart 6.0.0); **OpenSearch** is a one-replica StatefulSet; **Percona** pxc and haproxy, the **AIStor object store** and **Kafka** are expected to be re-created by their operators from the changed custom resource; this is not verified from operator source. The live run's run 2 records, for Percona, OpenSearch, Strimzi and Kafka, whether each placed pod was re-created and became Ready after the upgrade.

`helm upgrade --reuse-values` keeps an old `nodeSelector.node`, which Kubernetes ANDs with the new affinity; that still works on a `node`-labelled cluster and fails on an `eyelevel_node`-only one. The README does not document moving running releases (remediation invariant above), so it carries no `--reuse-values` text. Rollback is `helm rollback <release>` or re-applying the previous settings file; both restore node-only placement, which works on any node still labelled `node`. A stuck `eyelevel_node`-only cluster rolls forward by labelling its nodes `node=<value>` as well, or by upgrading with the new settings. No data, schema or volume changes.

### 8. Live proof on kind (plan amendment P3)

One kind config, one control plane and two workers. The control plane keeps kind's `NoSchedule` taint in a multi-node cluster, and the second worker stays unlabelled, so a pod with no rule could land there; a placed pod on the labelled worker therefore shows the rule, and each pod's own `spec.affinity` and `spec.nodeSelector` keys are recorded as well. Chart versions are pinned for repeatability: `pxc-operator` 1.20.1, `pxc-db` 1.20.0, `opensearch` 3.11.0 (or the version the 0.3.0 docs pin if groundx-on-prem#173 has landed first), `strimzi-kafka-operator` 1.3.1, and the Kafka chart from the worktree path. OpenSearch follows `docs/upgrades.md` "Installing OpenSearch": a random admin password goes into Secret `opensearch-admin` through a shell variable that is never printed, and an `opensearch-admin.values.yaml` that only references the Secret. Docker Desktop on the run machine reported 10 CPUs, about 12 GB and `vm.max_map_count = 262144` on 2026-12-01.

- **Run 1, `eyelevel_node` only.** Label the first worker `eyelevel_node=eyelevel-cpu-only`. Control: install the Strimzi operator from the unfixed `strimzi/values.yaml` (from `git show $(git merge-base HEAD origin/0.3.0):helm/values/strimzi/values.yaml`), wait 120 s, and record that the pod is Pending with a `FailedScheduling` event naming node affinity or selector. Upgrade that release with the fixed file and `--version`, then install Percona, OpenSearch and the Kafka chart from the fixed files, and wait for Ready.
- **Run 2, `node` only.** Recreate the cluster from the same config (`kind delete cluster`, then `kind create cluster`; this avoids `helm uninstall` and namespace deletes, which the workspace permissions deny). Label the first worker `node=eyelevel-cpu-only`. Install the four services from the unfixed settings and the merge-base Kafka chart 0.2.7, wait for Ready, then upgrade each release with a pinned `--version`, the fixed settings file or chart 0.2.8, and no `--reuse-values` and wait for Ready again. This proves the legacy-upgrade path that ends on the fixed settings; it is a superset of the plan's "install from the fixed seeds".
- **Ready criteria.** Strimzi operator Deployment available; `kubectl wait kafka/stream-cluster --for=condition=Ready`; `pxc/db-cluster` status `ready`; OpenSearch StatefulSet rolled out; then every pod in the namespace Ready apart from pods in phase `Succeeded`.
- **Evidence.** The runner script, kind config and outputs live in the workspace at `.sdd-state/GX-194/live-proof/`, never in the service repo. Each step writes `<run>/<NN>-<step>.log` with the command, exit code and output of `kubectl`/`helm` commands only (never `helm template`, `--dry-run`, `--debug` or `kubectl get secret`). `summary.json` holds, per run, `label`, `exit_code`, `all_ready`, `all_on_labelled_node`, and per pod name, node, readiness, UID before and after an upgrade, and placement keys; plus the control's `pending` flag. `seeds.sha256` lists the SHA-256 of every settings file and Kafka chart file the fixed steps used, as paths relative to the worktree root, so `shasum -a 256 -c` from the worktree proves the evidence matches the files under review.
- **Stop condition.** Success is every placed pod Ready on the labelled worker in both runs. Any pod still Pending or not Ready after its wait is a blocker to diagnose, not to skip; an image with no arm64 build, or a run that cannot finish on this machine, is escalated rather than worked around.
- AIStor and the Chainguard MinIO settings are proven by the decision 2 render and cited chart source only (AIStor needs a licence and Chainguard images a private registry).

### 9. Running the gate

`validate-helm.sh` calls bare `helm` and `python`. `GX_ON_PREM_HELM` is honoured only by the pre-push hook, which puts that binary on `PATH` for the gate (`scripts/githooks/groundx-on-prem/pre-push-helpers.sh` L18-L27 in the workspace repo). On the build machine the `PATH` helm is v4.2.2 (observed 2026-12-01), so `GX_ON_PREM_HELM=$HOME/.local/bin/helm-v3.19.0 bash .build/bin/validate-helm.sh` alone would run helm v4. Run it with a temporary directory holding `helm` linked to the v3.19.0 binary and `python` linked to `python3`, put first on `PATH`, then check `git status` for snapshot changes. No snapshot should change: no GroundX chart template changes, and the Kafka chart has no snapshots.

## Existing mechanisms

- **Either-label node affinity in the settings files** → `groundx.renderAffinity` (`src/groundx/templates/_helpers/elements/affinity.tpl`). Settings files are not templates, so the helper cannot be called; the files copy its rendered shape and term order. Decision: reuse the shape; no new helper.
- **Kafka toleration for both keys** → `groundx.renderTolerations` (`src/groundx/templates/_helpers/elements/tolerations.tpl`). The subchart cannot include the parent chart's helpers; the template copies the shape. Decision: reuse the shape.
- **Node-placement check in `validate-helm.sh`** → searched `.build/` and `src/groundx/tests/files/*.sh` for `nodeSelector`, `nodeAffinity` and `eyelevel_node`: no close existing mechanism found. Nearest: `verify_mirrors()` and `verify_no_stale_strings()` in `.build/bin/verify-storage-contract.py` (file comparison and string patterns, no YAML structure) and the inline Python sections of `validate-helm.sh`. Decision: a new inline section in the L227/L468 pattern (decision 5).
- **Mirror check for the edited settings files** → `verify_mirrors()` covers `templates/`, the storageclass prereq and top-level `values.yaml`/`values.schema.json`, not `values/**` or `prereqs/kafka-cluster`. Extending `MIRRORED_FILES` is outside the approved plan; this change checks the edited pairs with `cmp` and `diff -r` in its tasks.
- **Live Kafka proof** → the `live-strimzi-kind` and `strimzi-migration-kind` CI jobs. They prove the legacy `node` label on a single-node kind cluster for Strimzi and Kafka only. Decision: keep them unchanged (P3) and add a local, uncommitted kind run that covers both labels and Percona and OpenSearch.
- **README guidance** → the existing `#### Node Groups` and `### Configure Node Groups` sections cover GroundX pods only. Decision: add one short adjacent section rather than a new guide.

## Risks / Trade-offs

- [An operator upgrades with `--reuse-values`] → pods keep requiring `node`; works on legacy clusters, stays Pending on `eyelevel_node`-only ones. Mitigation: the README's label rule fixes the Pending pods whatever the upgrade carried over; the README documents no upgrade command of its own.
- [Unpinned README installs pull a newer upstream chart that moves the placement field] → the setting silently stops applying. Mitigation: none in this change (pinning the install commands is out of scope); the decision 2 table records the versions verified.
- [Harness documents describe the 0.3.0-line settings before release] → handled by the harness PR's merge hold (`contract.md`).
- [The kind run cannot pull an image on arm64] → escalate; never substitute a different image and report success.
- [Kafka chart 0.2.8 is unpublished] → the README's registry install still resolves 0.2.7, which selects only `node`. The README section says the either-label Kafka behaviour starts at chart 0.2.8.
