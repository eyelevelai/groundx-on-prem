# Repository guidance

Read this guide before editing the repository. Paths in commands and code examples
are relative to the repository root.

## What this repo is

`groundx-on-prem` is the **infra** repo of the GroundX workspace: a **Helm chart** (version and
image app version come from `src/groundx/Chart.yaml`, Helm 3.8+ / Go templating) plus a Bash operator CLI and an optional Terraform
path (`terraform/aws/`, for provisioning AWS infrastructure ahead of the Helm install, and for
maintaining AWS infrastructure already provisioned through it — see the note below) that package the commercial **GroundX RAG platform** (document ingestion + hybrid text/vector
search + re-ranking + LLM summarization) for **self-hosted / air-gapped Kubernetes**. There is **no
application source code here** — the product ships as **pre-built private container images**
(`public.ecr.aws/c9r4x6y5` by default); this repo only contains the chart, example configs, operator
tooling, and the `terraform/aws/` path that provisions and maintains the AWS infrastructure those
images run on. The contract this repo exposes is
its **deployment surface** (`values.yaml` + `values.schema.json`), not an app API. K8s targets:
`eks`, `aks`, `gke`, `openshift`, `minikube` (selected via `cluster.type`). It has **no in-tree code
dependency on any other `groundx-*` repo** (verified).

## How to run and test

Follow [CONTRIBUTING.md](../../CONTRIBUTING.md) for focused regression coverage and PR guidance.

- **Lint / render:** `helm lint src/groundx` · `helm template src/groundx -f src/groundx/values/minikube/values.yaml -f src/groundx/tests/files/values.search-credentials.yaml`
- **Test:** `.build/bin/validate-helm.sh` runs the full local gate (lint + `helm unittest` +
  dual-surface render checks) and is the entrypoint to prefer. It generates the throwaway
  Google-OCR credentials fixture the OCR unit tests need; a bare `helm unittest src/groundx` fails
  the `celery` OCR case with `layout.ocr.credentials file not found` unless that fixture exists, so
  generate it first or run the gate. It requires the `helm-unittest` plugin, pinned at
  `.build/HELM_UNITTEST_VERSION` (see GX-22 — the gate also byte-verifies the installed binary
  against `.build/HELM_UNITTEST_BINARY_SHA256`, not just the declared version, since the plugin's
  own installer can leave a stale binary behind a correct-looking version string):
  `helm plugin install https://github.com/helm-unittest/helm-unittest.git --version "$(cat .build/HELM_UNITTEST_VERSION)"`,
  and `yq` (mikefarah v4 line) for the `probe-mirror-drift` guard's field-level renders
  (`src/groundx/tests/files/verify-probe-mirror-drift.sh`). Do not regenerate the `__snapshot__`
  golden files with `helm unittest -u src/groundx` — see the "Agent boundaries" section below for
  why and for the correct method.
- **Helpers:** `bin/uuid` generates the UUIDs needed for `admin.apiKey` / `admin.username`
- **Real install from this checkout** (needs a cluster + license and a complete env values file):
  `helm upgrade --install groundx src/groundx -n eyelevel -f values.ranker-only-eks.yaml`
  Use the environment-specific values file for the target cluster. Do not set extract image tags
  manually for a normal release; the extract workloads default to the chart `appVersion`.
- **Published chart install** (customer/released chart path):
  `helm repo add groundx https://registry.groundx.ai/helm && helm repo update`
  then `helm install groundx groundx/groundx -n eyelevel -f values.yaml`
- **Temporary app-image canaries:** this repo does not build `ai-server` images. Build deployable
  `python-api`, `ranker-inference`, and related image tags from the owning repo's GitHub Actions
  `Build Containers` workflow on the exact branch/SHA under test, then deploy them with explicit
  Helm image overrides. Do not rely on local Docker as the primary deployable-image path. If an
  API/worker contract changes, override all affected images together and verify every consumer on
  the Celery queue is compatible. Hosted prod can have external `inf*@ip-*` workers on the same
  ranker `inference_queue`; the chart only controls the Kubernetes workers. Isolate the queue before
  a Kubernetes-only payload-contract canary.
- **Quality gates that MUST pass before any PR merges:**
  - `.build/bin/validate-helm.sh` — lint + `helm unittest` snapshot tests + dual-surface render checks; **this is the CI gate** (`.github/workflows/helm-tests.yml` runs it on ready PRs, pushes to `main` and version branches, releases and manual dispatch) and the **only** check that guards template changes. It generates the OCR credentials fixture first (see Test above).
  - `helm template src/groundx -f src/groundx/values/minikube/values.yaml -f src/groundx/tests/files/values.search-credentials.yaml` — render check (must render cleanly).

## Privileged operations

This repo is marked **`privileged: true`** in `workspaces/groundx/repos.yml`. Its tooling holds broad
cluster- and cloud-control authority. **Read these scripts freely; never execute the destructive ones
without explicit human authorization.**

- **`bin/operator`** deploys **and DESTROYS** (`-c` clear mode) Helm releases and Terraform stacks for
  any component — **including stateful data stores (`db`, `file`, `search`)**. It can delete stateful
  infrastructure.
- **`bin/environment`** creates/destroys **AWS VPCs and EKS clusters** via `terraform apply
  --auto-approve` / `terraform destroy` (`bin/shared/util:deploy()`). Full cloud teardown, **no
  confirmation gate**.
- **`src/build.sh`** runs `aws s3 cp … s3://eyelevel-upload/helm/ --recursive` — **publish rights to
  the PUBLIC Helm chart bucket** (`registry.groundx.ai/helm`). Maintainer-only.
- Charts request **GPU resources, PersistentVolumes, LoadBalancer Services/Ingress** (ALB, OpenShift
  Routes), **RBAC** (`rbac.authorization.k8s.io`, `apiregistration.k8s.io`, `external.metrics.k8s.io`),
  and a **custom APIService / metrics server**.
- Init containers run **arbitrary `wget | tar` from `upload.groundx.ai`** — a supply-chain surface for
  GPU model weights.

## Agent boundaries

- **You MAY edit:** `src/groundx/` (the **source of truth** — all chart changes go here), `src/opensearch/`,
  `src/containers/`, `monitoring/`, `bin/` logic (with the privileged caveats above), docs.
- **You MUST NOT edit these as source-of-truth artifacts:**
  - **`helm/` as an independent source** — **do not edit it independently.** It is a near-identical
    published mirror of `src/groundx` (tests/ removed, `Chart.yaml` reordered). Edit `src/groundx/`
    first, then sync the matching changed files into `helm/` when the change needs to ship through
    the published chart. Reason: **mirror**. ⚠️ **Enforcement: partial** — there is still no in-repo
    script that regenerates `helm/` from `src/` or a check that asserts the two trees match in
    general. `.build/bin/validate-helm.sh` does run
    `src/groundx/tests/files/verify-probe-mirror-drift.sh` (FRA-145), which renders both trees and
    fails the gate if the five API-pod probe-timing fields (`livenessProbe`/`readinessProbe`
    `timeoutSeconds`/`failureThreshold`) disagree between them — a narrow, field-scoped guard, not
    general mirror-sync enforcement. Every other field pair is still manual sync, latent
    drift; a prime cleanup target (logged in `service.yaml` `known_gaps`).
  - **`src/groundx/tests/__snapshot__/*.snap`** — generated golden files. Do not hand-edit casually.
    **Do not regenerate with `helm unittest -u src/groundx`**: the installed `helm-unittest` plugin
    (v1.1.2) drops required empty-render snapshot labels on `-u` regeneration (e.g.
    `disabled-api`/`disabled-workspace`/`workspace-metrics-config`) and reorders others, which the
    repo's own `.build/bin/verify-helm-snapshots.py` guard then fails. Instead, hand-patch the
    affected snapshot(s) for the new/changed fields, then verify byte-exact by running
    `helm unittest` **without** `-u` (which compares against the committed snapshot rather than
    rewriting it) followed by `verify-helm-snapshots.py`. Reason: **generated**. Enforcement:
    `helm-tests.yml` CI asserts rendered output matches these snapshots.
  - **`helm-releases/*.tgz`** — build outputs of `src/build.sh` (`helm package`). Never edit.
  - **`terraform/**/.terraform.lock.hcl`** — generated lockfiles. Never edit.
- **`terraform/aws/`** is an optional path for provisioning AWS infrastructure (VPC and/or EKS
  cluster) ahead of the Helm install, and the supported path for maintaining AWS infrastructure
  already provisioned through it. The 2025-11-04 migration retired the previous hybrid
  terraform-helm approach to deploying the *application* (now a pure Helm release); it did not
  retire Terraform's role in provisioning or maintaining the AWS infrastructure — see README.md's
  "Terraform Deployment (terraform/aws/)" section, including the EKS cluster-version configuration
  it documents.
- **Production infra upkeep.** Never change GroundX hosted production AWS by hand: record every change in `groundx-production-infra` in the same change, adding the resource if it is missing. Adoption is partial, so apply through whatever currently manages the resource.

## Customer-facing documentation

GroundX On-Prem is a customer-facing product repository. Its main README is the
product introduction and quick start. Write for a human evaluating the product
or installing it for the first time.

- Use concise, plain English. Explain necessary technical terms and make every
  section understandable without chat history or internal engineering context.
- Allocate space by importance to the reader. Keep the product's purpose,
  deployment choices, essential requirements, main Helm installation path and
  first-use verification easy to find.
- Put minor features, optional integrations, provider-specific alternatives,
  tuning, diagnostics and detailed upgrade procedures in dedicated guides.
  Link them where they help the reader. Adding a feature does not justify a
  section in the main README.
- Keep critical safety warnings beside the affected installation or upgrade
  step. Link the full procedure without hiding prerequisites, security limits
  or compatibility requirements. Preserve useful instructions when moving them.
- Keep implementation details, CI commands and contributor procedures in
  contributor or agent documentation. Avoid repeating them in customer guides.
- Use specific, supported product claims. Qualify security and air-gap claims
  by the required deployment configuration; avoid blanket promises or
  unsupported superlatives.
- Before expanding the README, ask whether the content helps a new customer
  evaluate, install or begin using GroundX. If it serves a narrower task, update
  the relevant guide instead.

## Maintaining the on-prem skill

When deployment behavior or documentation paths change, check the affected
`groundx-studio-harness/skills/groundx-on-prem/` references. Update those that no
longer match, or note that they remain accurate. Use the same customer guides and
current chart sources for both humans and agents. The Harness maintenance guide
owns its existing validation and packaging steps; no automatic cross-repo sync is
required.

## Customer starter values

[`sample.values.yaml`](../../sample.values.yaml) is the minimal customer-facing starter
for a new full Helm installation. Customers copy it to their own `values.yaml`,
customize it and pass that file to Helm with `-f`. They retain their customized
file for upgrades. The sample is not the chart's default values or a catalog of
supported features.

- Include only critical installation choices: license, administrator identity,
  cluster/storage selection, database/search credentials and file-access setup.
  Add a setting only when a new customer needs to consider it before installing,
  not merely because a feature was added.
- Keep optional features, provider-specific configuration and tuning in their
  dedicated guides or examples. Do not add Cognito settings or other optional
  blocks, even as commented examples. Link [identity modes](../on-prem-identity.md)
  and the [full values reference](../../helm/README.md) instead.
- Use replacement placeholders and short, plain-English comments. Do not include
  real credentials, usable example passwords, repeated defaults, debugging
  settings, migration procedures or internal implementation notes.
- The sample explicitly enables file access; packaged chart defaults remain
  unchanged. Keep privacy and transport verification flags false until the
  operator completes the [required checks](private-file-access.md).
- Keep the sample, README instructions and existing sample-render tests aligned.
  Use supported schema keys and preserve required installation choices when
  simplifying it. Existing customers must never replace their values with this
  sample as an upgrade step.

## Where specs live

- OpenSpec: `openspec/changes/` (active), `openspec/changes/archive/` (shipped).
- Workflow: `/opsx:propose <change>` → `/opsx:apply` → `/opsx:archive`. Default driver `/opsx:continue`.
- Superpowers methodology is active in the harness and triggers automatically.

## Repo-specific gotchas

- **`helm/` ↔ `src/groundx/` duplication has no regen script** — the single most important hazard.
  A change to `src/groundx/` that isn't mirrored into `helm/` silently ships stale templates until
  the gate catches it. Sync both, every time. There IS a drift check: `verify_mirrors()` in
  `.build/bin/verify-storage-contract.py` byte-compares the full `src/groundx/templates` tree
  against `helm/templates` on every gate run and fails on any mismatch (see GX-22). The five
  API-pod probe-timing fields are separately drift-guarded by
  `src/groundx/tests/files/verify-probe-mirror-drift.sh` (FRA-145), a narrower rendered-output
  check that predates and still complements the full-tree one.
- **`upload.groundx.ai` model-weight download is HARDCODED** in inference init-containers — an
  **air-gap blocker**; offline installs seed the model files and `complete.<model>` into the model
  volume ([inference model downloads](../upgrades.md#inference-model-downloads)).
- **The `download-model` init container locks a write-opened fd** (`exec 9>>"$lock"; flock -n 9`).
  Busybox `flock FILE cmd` opens the file read-only and never gets the lock on EFS.
- **Hosted ranker-only EKS is migration-state, not generic chart truth.** As of 2026-07-23,
  hosted search inference is two EC2 `search-inference-*.groundx.ai` servers plus one EKS
  `ranker-inference` pod. One EKS replica can mean one GPU node; judge HPA behavior with
  GPU node-group scale-up and model readiness, not just pod count.
- **The `groundx.extract` config binding is UNSCHEMATIZED.** `extract-config-py.yaml` generates Python
  that does `from groundx.extract import (AgentSettings, ContainerSettings, ContainerUploadSettings,
  GroundXSettings)` — binding to constructor signatures in the `eyelevel/extract` **image**, not this
  repo. A field rename in the image **silently breaks rendering**; nothing validates it.
- **The `api.groundx.ai` callback is opt-in and air-gap-safe by default** — `extract.callbackUrl`
  defaults to the in-cluster `groundx` `/api`; it only leaves the cluster if a user sets it explicitly.
  It is the **only** edge that can phone home to hosted GroundX.
- **Plaintext secret defaults in example values** (OpenSearch password; `minio123` in the Chainguard
  sample `values/chainguard/values.yaml`) — example only, but a footgun if copied to prod.
- **Credential-bearing config maps render as `Secret`s, not `ConfigMap`s** (GX-17): `config-yaml-map`,
  the `*-config-py-map`s (extract/ranker/summary/layout/workspace), and `*-ocr-credentials-map` are
  `kind: Secret` (mounted as file volumes exactly as before) so workload credentials never sit in a
  plaintext ConfigMap. Non-secret maps (`*-supervisord-conf-map`, `*-gunicorn-conf-py-map`,
  `config-models-map`, `ldconfig-symlink-map`) stay `ConfigMap`. The consuming apps are unaffected —
  they read the same mounted file regardless of source.
- **Data-driven templating:** there are only ~5 workload templates
  (`templates/app/{api,celery,inference,golang,metrics}.yaml`); each `range`s over a list of service
  names and resolves per-service config via `include (printf "groundx.%s.settings" $name)`. **All
  per-pod detail lives in `_helpers/*.tpl`** — to understand any pod, read its `.settings` helper.
- **Config-hash restart pattern:** Deployments annotate `config-hash: {{ …sha256sum }}` of their
  config maps (now a mix of `Secret` and `ConfigMap` — see the credential-map note above), so editing
  `config.py`/`gunicorn_conf.py`/`supervisord.conf` forces a rollout.
- **`existing: {}` swap-out:** every backing service (`cache`, `db`, `file`, `search`, `stream`) is
  either deployed by the chart or attached to external infra via its `existing:` block; only `file`
  also takes a `serviceType`. AWS SQS uses neither: it is set per queue under `stream.topics` (see
  README "Using AWS SQS").
- **Neo4j (`graph`)** is wired in legacy `bin/`/Terraform but absent from the current `src/groundx`
  chart — treat as legacy-Terraform-only / likely dead in the Helm path (unconfirmed).
- The strict deployment contract is **`src/groundx/values.schema.json`** (1693 lines,
  `additionalProperties: false` on most blocks). Changes there have broad blast radius.

## OpenSpec

OpenSpec manages the **documentation lifecycle** for this repo (proposal → specs → design →
tasks). **Implementation** is done with **Superpowers** (brainstorm → plan → TDD → review →
finish), which is ambient in the harness and triggers automatically. All spec work runs inside
this repo on the feature branch.

**Schema:** `spec-driven` (official)   **Role:** `infra`   **Profile:** `custom`   **Default command:** `/opsx:continue`

Per-artifact content rules live in `openspec/config.yaml`. Inspect templates and runtime
guidance with `openspec instructions <artifact>`.

### Default slash command

`/opsx:continue` — the recommended driver for this repo.
- `/opsx:ff` — small, low-risk changes; all artifacts at once.
- `/opsx:continue` — large or correctness-sensitive flows; one gated artifact at a time.
- `/opsx:explore` — think first; useful when the approach is unclear.

### Skills used by the artifacts

- Open design questions in a proposal → `superpowers:brainstorming`.
- Given/When/Then scenarios in specs → `superpowers:test-driven-development`.
- Architectural decisions → `architectural-decision-records` skill; write ADRs to
  `docs/adr/<LINEAR-TICKET>-<kebab>.md` (Linear ticket prefix mandatory). Cross-service
  decisions live in the **producing** repo and are referenced from consumers' `design.md`.

## Private file access

See [the file-access operator contract](private-file-access.md) for gateway/storage endpoints, credentials, migrations, local clients, the extraction `public_read` setting and per-provider activation evidence.

## Large file delivery

See [the operator guide](large-file-delivery.md) for the optional worker, shared Google credentials with OCR, transport and activation checks.

## Optional post-processing

See [optional post-processing](post-processing.md) for queue support,
retry admission, compatible images and draining before disablement.

## Database upgrades

See [the migration gate](database-upgrades.md) for the pre-upgrade Job, compatible image requirement, fresh-install ordering and rollback.

## EKS cost controls

See [the operator guide](eks-cost-controls.md) for CPU disk defaults, node replacement, and CloudWatch configuration.
