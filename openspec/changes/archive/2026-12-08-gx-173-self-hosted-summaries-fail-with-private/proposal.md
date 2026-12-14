## Why

With `fileAccess.caSecretName` set, the chart mounts the operator CA at `/var/run/groundx/file-access/ca.crt` and sets only `SSL_CERT_FILE`. Python `requests` ignores `SSL_CERT_FILE`, so self-hosted `summary-inference` (vLLM fetches `image_url` through a plain `requests.Session`) fails with `CERTIFICATE_VERIFY_FAILED` on file-access image URLs served with a private CA. Summaries fail for installs that use a private CA.

Authority: the GX-173 Linear issue body. The existing `operator-ca-trust` spec lists only `SSL_CERT_FILE` and says no other environment variable is added, so it needs a delta.

## What Changes

- The single helper `groundx.fileAccess.caEnv` also renders `REQUESTS_CA_BUNDLE` with the same path as `SSL_CERT_FILE`, under the same `caSecretName` gate. Every workload that already gets `SSL_CERT_FILE` gets it, including `summary-inference`.
- `helm/` mirrors the `src/groundx/` helper edit byte for byte.
- Tests extend existing files only: `inference_test.yaml` (a `summary-inference` main container env case, plus a `REQUESTS_CA_BUNDLE` assertion on the existing init-layout case) and `file_settings_test.yaml` (an assertion in the GX-130 metrics/Go case). No snapshot is regenerated.
- The `operator-ca-trust` spec is modified so the requirement lists both variables and no longer says no environment variable is added.
- `docs/agents/private-file-access.md` names both variables and states that the bundle must hold the public roots plus the private CA. `docs/upgrades.md` gains a short behaviour-change note; its Redis TLS section is left unchanged.
- No new values key, template or image change. With `caSecretName` empty (the default) the rendered manifests are expected to stay the same. Not breaking.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `operator-ca-trust`: the operator CA is delivered through both `SSL_CERT_FILE` and `REQUESTS_CA_BUNDLE`, so Go and Python clients in every GroundX application workload trust it.

## Blast radius and rollout

- **Who redeploys.** Only installs that set `fileAccess.caSecretName`. Pods that already carry the CA mount are replaced on upgrade because their environment changes.
- **Key empty.** No rendered change is expected; the existing snapshots are not regenerated.
- **What can break.** `REQUESTS_CA_BUNDLE` makes `requests` use only the mounted bundle, replacing the default `certifi` roots. A bundle holding only the private CA breaks Python calls to public HTTPS endpoints from ai-server pods. The complete bundle (public roots plus private CA) therefore becomes mandatory, not advised; the docs say so. `SSL_CERT_FILE` already has the same replace-the-roots effect for Go.
- **Data.** No database, volume or stored data changes.
- **Rollback.** Clear `caSecretName` and upgrade again, or `helm rollback`.
- **Proof.** Live validation of a summary stage on EKS is run by the orchestrator, outside this change's tasks.

Open design questions: none.

## Impact

- Templates: `src/groundx/templates/_helpers/app/file-access.tpl` and `helm/templates/_helpers/app/file-access.tpl`.
- Tests: `src/groundx/tests/inference_test.yaml`, `src/groundx/tests/file_settings_test.yaml`.
- Specs: `openspec/specs/operator-ca-trust/spec.md`.
- Docs: `docs/agents/private-file-access.md`, `docs/upgrades.md`.
- Consumers: no cashbot-go or ai-server change. The harness documents the variable in its own change.
- Out of scope: bundled OpenSearch demo certificates (GX-90) and Celery Redis verification (GX-131).
