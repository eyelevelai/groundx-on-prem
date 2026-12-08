# Tasks — GX-173: deliver the operator CA to Python clients through REQUESTS_CA_BUNDLE

Checks run from the repo root via `bash -c`. Helm commands use `"${GX_ON_PREM_HELM:-$HOME/.local/bin/helm-v3.19.0}"` and first confirm helm v3.19.0; the unittest check also confirms the helm-unittest plugin version pinned in `.build/HELM_UNITTEST_VERSION`. No check uses `helm unittest -u`, prints a rendered manifest, or executes a file inside this repo. The unittest check runs on a `mktemp -d` copy of `src/groundx` that holds the throwaway Google-OCR fixture, then deletes the copy.

Mirror rule: every template edit under `src/groundx/templates/` is copied byte for byte into `helm/templates/` in the same task. No `__snapshot__` file changes in this change.

The full gate, `.build/bin/validate-helm.sh`, runs as the `groundx-on-prem` pre-push hook at hand-off; no task below runs it. Live proof of the summary stage on EKS is run by the orchestrator and is not a task here.

## Rollout sequence (secret change, no SQL)

1. The operator confirms the CA Secret's `ca.crt` is a complete trust bundle (public root CAs plus the private CA).
2. Upgrade the chart; pods that carry the CA mount are replaced because their environment changes.
3. Confirm every pod is Ready and a document's summary stage completes.

Rollback: clear `caSecretName` and upgrade, or `helm rollback`.

## 1. Thin slice: summary-inference and every CA workload get REQUESTS_CA_BUNDLE

- [ ] 1.1 In `src/groundx/templates/_helpers/app/file-access.tpl`, add `- name: REQUESTS_CA_BUNDLE` with `value: /var/run/groundx/file-access/ca.crt` after the `SSL_CERT_FILE` entry of `groundx.fileAccess.caEnv`, inside the existing `caSecretName` condition; copy the file to `helm/templates/_helpers/app/file-access.tpl`. The cases in `inference_test.yaml` and `file_settings_test.yaml` are already authored and fail on the unchanged helper; the existing snapshot suites must pass unchanged (design decisions 2, 3 and 5)
  check: H="${GX_ON_PREM_HELM:-$HOME/.local/bin/helm-v3.19.0}"; "$H" version --short | grep -q '^v3\.19\.0+' && "$H" plugin list | grep -Eq "^unittest[[:space:]]+$(sed 's/^v//' .build/HELM_UNITTEST_VERSION)[[:space:]]" || exit 1; d=$(mktemp -d) || exit 1; cp -R src/groundx/. "$d"/ && mkdir -p "$d/files/ocr" && printf '{\n  "type": "service_account",\n  "project_id": "groundx-helm-test",\n  "private_key_id": "test",\n  "client_email": "test@groundx-helm-test.iam.gserviceaccount.com",\n  "token_uri": "https://oauth2.googleapis.com/token"\n}\n' > "$d/files/ocr/gcv-test.json" && "$H" unittest -f tests/inference_test.yaml -f tests/file_settings_test.yaml -f tests/metrics_test.yaml -f tests/golang_test.yaml "$d"; rc=$?; rm -r -- "$d"; [ "$rc" -eq 0 ] && diff -r src/groundx/templates helm/templates && [ -z "$(git status --porcelain -- src/groundx/tests/__snapshot__)" ]

## 2. Operator docs

- [ ] 2.1 In `docs/agents/private-file-access.md`, extend the `caSecretName` bullet: the chart sets both `SSL_CERT_FILE` (Go clients) and `REQUESTS_CA_BUNDLE` (Python `requests` clients) in every GroundX application workload, and the `ca.crt` bundle must hold the public root CAs plus the private CA, because both variables replace the container's default roots and a private-CA-only bundle breaks calls to public HTTPS endpoints. Replace the existing "Use a complete trust bundle when those processes also contact other HTTPS services." sentence with that mandatory wording; keep the other sentences
  check: t=$(tr -s ' \n' '  ' < docs/agents/private-file-access.md) && grep -qF 'REQUESTS_CA_BUNDLE' <<<"$t" && grep -qF 'public root CAs plus the private CA' <<<"$t" && ! grep -qF 'Use a complete trust bundle when those processes also contact other' <<<"$t"
- [ ] 2.2 In `docs/upgrades.md`, add a short section "Private CA for Python clients" between "Go service shutdown grace periods" and "OpenSearch", and one matching line in the contents list: setting `fileAccess.caSecretName` now also sets `REQUESTS_CA_BUNDLE`, pods carrying the CA restart on upgrade, and the bundle must hold the public root CAs plus the private CA. Leave the "Redis TLS upgrades" section unchanged
  check: awk '/^## Redis TLS upgrades/{r=1;next} /^## /{r=0} r' docs/upgrades.md | grep -qF REQUESTS_CA_BUNDLE && exit 1; awk '/^## Private CA for Python clients/{s=1;next} /^## /{s=0} s' docs/upgrades.md | grep -qF REQUESTS_CA_BUNDLE && grep -qF '(#private-ca-for-python-clients)' docs/upgrades.md

See workspace `openspec/changes/gx-173-self-hosted-summaries-fail-with-private/tasks.md` for cross-service coordination and deferred items (the `groundx-studio-harness` documentation of the variable).
