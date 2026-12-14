Motivation and blast radius are in `proposal.md`; requirements are in `specs/operator-ca-trust/spec.md`.

## Goals / Non-Goals

**Goals:**

- Every workload that already receives the operator CA also trusts it from Python `requests` clients, so `summary-inference` can fetch file-access image URLs served with a private CA.
- Installs that leave `fileAccess.caSecretName` empty render the same manifests as before.

**Non-Goals:**

- No new values key, template, mount path, volume name or image change, and no opt-out switch for the new variable.
- No change to cashbot-go, ai-server or the file-access gateway, and TLS verification is not relaxed.
- Bundled OpenSearch demo certificates (GX-90) and ai-server Celery Redis verification (GX-131).
- Documenting the variable in `groundx-studio-harness` is that repo's own change.

## Decisions

### 1. Invariant

A workload's CA trust follows `fileAccess.caSecretName` alone, and `SSL_CERT_FILE`, `REQUESTS_CA_BUNDLE`, the `file-access-ca` mount and the `file-access-ca` volume always appear together on the same workloads. The spec carries a scenario per surface (summary-inference, init-layout, metrics and Go) that fails when only `SSL_CERT_FILE` is rendered, and one that must not block (an empty key keeps the committed snapshots).

### 2. Add the variable inside the one existing helper

`groundx.fileAccess.caEnv` (`src/groundx/templates/_helpers/app/file-access.tpl`) gains a second entry, `REQUESTS_CA_BUNDLE` with the same path, under its existing `caSecretName` gate. It is the only template that renders `SSL_CERT_FILE`; its callers are `api.yaml`, `celery.yaml`, `golang.yaml`, `inference.yaml`, `metrics.yaml`, `schema-migration.yaml` and `celery-worker.tpl`, and each already includes the helper whole. No caller changes. The mirror `helm/templates/_helpers/app/file-access.tpl` is copied byte for byte.

Alternative considered: set the variable only on the summary-inference container in `inference.yaml`. Rejected: the ranker and layout Python containers and the Celery workers need the same trust, the helper is already the single delivery point, and a per-container variable would break the invariant that the variables travel together.

### 3. Both variables go to every caller

The metrics server and the Go Deployments receive `REQUESTS_CA_BUNDLE` although they run no Python, where it has no effect. Splitting the helper by runtime would add a parameter every caller must set correctly for no behavior gain.

### 4. The complete bundle becomes mandatory, in the docs

`REQUESTS_CA_BUNDLE` replaces the default `certifi` roots, as `SSL_CERT_FILE` already replaces system roots for Go. A bundle holding only the private CA would now break Python calls to public HTTPS endpoints from ai-server pods. The chart cannot inspect the Secret at render time, so `docs/agents/private-file-access.md` states that `ca.crt` must hold the public root CAs plus the private CA, and `docs/upgrades.md` carries a short behavior-change note in its own section; the Redis TLS section is not touched.

### 5. Tests extend existing files; no snapshot changes

The cases are already authored: a `summary-inference` main-container case in `inference_test.yaml`, a `REQUESTS_CA_BUNDLE` assertion on the existing init-layout case, and `REQUESTS_CA_BUNDLE` assertions on the metrics and Go Deployments in the existing GX-130 case in `file_settings_test.yaml`. At authoring time, a run of the two files against the unchanged helper reported three failing cases (summary, init-layout, metrics/Go). The empty-key outputs, summary-inference included, are proven by the existing committed snapshots (the "default: inference" case) and do not change, so no `.snap` file is regenerated; `git status --porcelain` on `src/groundx/tests/__snapshot__/` stays empty and `-u` is never run.

### 6. Mirror and gate

Task checks run helm v3.19.0 (`GX_ON_PREM_HELM`, else `~/.local/bin/helm-v3.19.0`) and the helm-unittest plugin pinned in `.build/HELM_UNITTEST_VERSION`, on a `mktemp -d` copy of `src/groundx` that holds the throwaway Google-OCR fixture, and never execute a script inside the repo. The full gate, `.build/bin/validate-helm.sh`, runs as the pre-push hook at hand-off.

## Existing mechanisms

- Environment variable delivery: `groundx.fileAccess.caEnv` in `src/groundx/templates/_helpers/app/file-access.tpl` is the existing mechanism and is extended; no new helper, key or flag is added.
- Tests: the existing cases named in decision 5 are extended; no new test file is created.
- Docs: the `caSecretName` bullet in `docs/agents/private-file-access.md` is extended. `docs/upgrades.md` gains one short section because its existing sections cover other topics; a search of its headings found no section on CA delivery other than Redis TLS, which is left untouched.

## Risks

- A private-CA-only `ca.crt` breaks Python HTTPS calls to public endpoints after upgrade. Mitigation: the mandatory complete-bundle statement in both docs; rollback by clearing `caSecretName` or `helm rollback`.
- Pods that carry the CA mount restart on upgrade because their environment changes. Installs with an empty `caSecretName` are unaffected.

Producer contract shapes: not applicable, no cross-service touchpoint (INDEPENDENT).

## Amendments

- 2026-12-09 (PR review): trimmed the tests to one assertion per new behavior. The summary case asserts only `REQUESTS_CA_BUNDLE`, and the metrics/Go `REQUESTS_CA_BUNDLE` assertions were dropped because the summary and init-layout cases already cover the one helper that renders it. `file_settings_test.yaml` is now unchanged.
