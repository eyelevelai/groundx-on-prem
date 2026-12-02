## Why

The README tells operators to label nodes `eyelevel_node` (`README.md` L280), and the GroundX chart accepts either `eyelevel_node` or the older `node` label (`src/groundx/templates/_helpers/elements/affinity.tpl` L12-L20). The shipped settings for the bundled backing services, and the Kafka prerequisite chart, still select nodes by `node` alone. On a cluster labelled the way the README says, the Percona, OpenSearch, MinIO AIStor, S4, Strimzi and Kafka pods stay Pending and the install cannot finish (GX-194). The gap dates from groundx-on-prem#34, which renamed the label everywhere except these files.

## What Changes

- **Backing-service settings accept either label.** The 11 shipped settings files per tree (Percona operator and cluster, OpenSearch, AIStor operator, object store and object-store upgrade, S4, Strimzi operator, Chainguard MinIO operator and tenant, Chainguard Strimzi operator), in `src/groundx/values/` and its byte-identical mirror `helm/values/`, stop selecting nodes by `node` alone. They hold 18 `node` placement sites per tree. Each file instead requires a node labelled `eyelevel_node: <value>` or `node: <value>`, the same two-term rule `groundx.renderAffinity` renders. Each file keeps its own value (`eyelevel-cpu-only`, or `eyelevel-cpu` in the Chainguard files) and any default pod anti-affinity the new setting would otherwise replace. Placement keys that the pinned upstream charts never read are removed rather than converted.
- **Kafka prerequisite chart accepts either label.** `prereqs/kafka-cluster/templates/cluster.yaml` (L36-L49, both copies) hard-codes `node` in its node affinity and toleration. It gains the `eyelevel_node` term and an `eyelevel_node` toleration beside the existing `node` ones. The chart version moves from 0.2.7 to 0.2.8 in both copies and in their README install examples. Packaging and publishing the chart stay a maintainer release step; the pipeline never runs `src/build.sh`.
- **The Helm check stops the old form returning.** `.build/bin/validate-helm.sh` gains a check that fails when a shipped settings file or a default render of either Kafka chart copy places pods in a form that a node labelled only `eyelevel_node` or only `node` does not satisfy: any `nodeSelector` on either label, or a `nodeSelectorTerms` list without both an `eyelevel_node`-only term and a `node`-only term. It also fails when it finds no files to inspect. One case is added to the existing `src/groundx/prereqs/kafka-cluster/tests/cluster_test.yaml`.
- **Install and upgrade text.** The README says that clusters still labelled `node` need no action. It also says that pods Pending on nodes labelled only `eyelevel_node` are fixed by keeping that label and adding `node` with the value the Pending pod selects, read from that pod's scheduling fields with `kubectl get pod`, and that moving running releases to the new seeds follows the normal upgrade guide (`docs/upgrades.md`). The Kafka chart README's Strimzi operator upgrade command stops setting `nodeSelector.node` and uses the shipped Strimzi settings file. `docs/storage/minio-migration.md` gets one sentence about how the shipped object-store upgrade file now differs from the file the migration tool generates.
- Unchanged: `chainguard/values.strimzi.cluster.yaml` and `prereqs/kafka-cluster/values.yaml` keep their `node:` key, because there it is the Kafka chart's value name, not a node label, and `--set node=` keeps working. GroundX's own pods, the Terraform node groups and the retired `terraform/groundx-operator/` charts are out of scope.

No change is **BREAKING**. A node labelled `node: <value>` still satisfies every new rule.

## Capabilities

### New Capabilities
- `backing-service-node-placement`: every shipped backing-service settings file and the Kafka prerequisite chart schedule pods on nodes labelled `eyelevel_node` or `node` with the shipped value, and `validate-helm.sh` rejects a shipped file or Kafka render that sets a `nodeSelector` on either label, or whose `nodeSelectorTerms` do not include both an `eyelevel_node`-only term and a `node`-only term.

### Modified Capabilities
- `object-store-install-and-upgrade`: the AIStor operator, object-store and object-store upgrade requirements stop requiring `nodeSelector.node: eyelevel-cpu-only` and require the either-label node affinity instead.
- `s4-storage-type`: the S4 settings requirement stops requiring `nodeSelector.node: eyelevel-cpu-only` and requires the either-label node affinity instead.
- `strimzi-kafka-v1-compat`: the version-alignment requirement moves the `groundx-strimzi-kafka-cluster` version string from 0.2.7 to 0.2.8 in both `Chart.yaml` copies and both README install examples.

## Impact

**Blast radius.** No GroundX-hosted environment (dev, staging or prod) installs these files automatically. They reach a customer or validation cluster only when an operator runs `helm install` or `helm upgrade` with them, as the README and `docs/storage/` guides describe. No script or Terraform in this repo installs them. The packaged GroundX chart also carries copies under `groundx/values/`. A cluster is affected only when its operator re-applies a seed or installs Kafka chart 0.2.8. GroundX chart templates do not change, so its render and snapshots are unchanged.

**What could break on rollout.**
- Each changed setting re-creates its pods. The shipped seeds run Percona, OpenSearch, the object store and Kafka with a single replica (`values/percona/values.cluster.yaml` L16 and L45, `values/opensearch/values.yaml` L15, `values/aistor/values.objectstore.yaml` L7, `prereqs/kafka-cluster/values.yaml` L11 and L15), so each is briefly unavailable during its own upgrade. The design phase confirms the S4 restart behaviour against the S4 chart.
- `helm upgrade --reuse-values` would keep an old `nodeSelector.node`. Kubernetes requires both a nodeSelector and a node affinity to match, so the pods would still need the `node` label. That works on a `node`-labelled cluster and leaves pods Pending on an `eyelevel_node`-only one, where the README's label fix applies.
- Upgrading a seed with an unpinned chart version can pull a newer upstream chart. The README section gives no upgrade command; the normal upgrade guide covers re-applying seeds.

**Data and stateful resources.** Percona, OpenSearch, AIStor/MinIO, S4 and Kafka own persistent volumes. On a cluster that already schedules them, the set of eligible nodes does not shrink, so the restarted pods can reach the same volumes. No data, schema or volume is changed or migrated.

**Rollback / rollforward.** Rollback is `helm rollback` of the affected release, or re-applying the previous seed file. Either restores `node`-only placement, which works on any node still labelled `node`. Rollforward on an `eyelevel_node`-only cluster that is already stuck is to label its nodes `node=<value>` as well, the workaround seen in GX-194, and then apply the new seeds.

**Consumers.** `groundx-studio-harness` reference docs restate the seed placement keys and the published Kafka chart version. They are updated in their own PR, which merges after 0.3.0 is released (see `contract.md`). Published charts up to 0.2.9 keep their `node`-only seeds.

**Open design questions:** none.
