#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

SEARCH_CREDENTIALS="src/groundx/tests/files/values.search-credentials.yaml"

RUN_JUNIT=0
PY="$(command -v python3 || command -v python)" || { echo "no python interpreter on PATH (need python3 or python)" >&2; exit 1; }

usage() {
  cat <<'USAGE'
Usage: .build/bin/validate-helm.sh [--junit]

Runs the GroundX Helm production chart gate from one stable entrypoint:
  - chart source line-ending guard (see GX-22)
  - helm lint for both chart surfaces
  - pinned helm-unittest plugin version guard
  - guard-script unit tests (stdlib scripts under .build/tests)
  - helm unittest for src/groundx, the helm/ mirror, the kafka-cluster subchart, and the storageclass chart
  - snapshot-rewrite-on-run guard (see GX-22)
  - google OCR credentials render for both chart surfaces
  - shared Google credential isolation, rotation and schema checks
  - snapshot label guard unit tests
  - snapshot label guard
  - workspace chart contract verifier
  - storage chart, generated AWS values, and template-mirror contract verifier
  - backing-service settings and kafka-cluster render node-placement guard (rejects placement a node labelled only eyelevel_node or only node cannot satisfy)
  - probe-mirror-drift guard (renders src/groundx and helm/ and compares the API-pod probe timing)
  - OpenSearch TLS seed values check (operator certificates only; seed mirrors byte-identical)
  - Percona seed values check (pxc.configuration is exactly [mysqld] then pxc_strict_mode=MASTER)
  - targeted render checks for both chart surfaces
  - git whitespace check

Options:
  --junit  Also write reports/helm-unittest.xml.
USAGE
}

for arg in "$@"; do
  case "${arg}" in
    --junit)
      RUN_JUNIT=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: ${arg}" >&2
      usage >&2
      exit 2
      ;;
  esac
done

# .gitattributes (see GX-22) only normalizes line endings for files checked out AFTER it lands --
# an existing checkout with core.autocrlf=true can still have these files on disk as CRLF against
# the LF blobs the committed snapshot hash annotations were computed from, which silently
# reproduces this ticket's original symptom (helm unittest snapshot mismatches that look like a
# real regression). `git add --renormalize .` alone does not fix this: it only rewrites the index,
# not the working-tree bytes, so it can report "nothing to stage" while the files are still CRLF
# on disk. Check the real files before anything else runs, so a stale checkout fails fast with the
# actual fix instead of failing later with a confusing snapshot diff.
echo "==> Verifying chart source line endings match .gitattributes (see GX-22)"
# `grep -q` as the last stage of a pipe under `set -o pipefail` can make this check silently pass:
# `-q` exits after the first match, which can SIGPIPE the upstream `git ls-files`/`grep` before they
# finish writing, and pipefail then reports THAT non-zero exit instead of the match `if` needs to
# see, so the `if` reads it as false. Confirmed to actually happen intermittently once the file list
# is large enough that grep's early exit outruns the writer. `grep -c` reads its input to completion
# either way, so this cannot happen.
crlf_count="$(git ls-files --eol -- src/groundx helm 2>/dev/null | grep 'attr/text eol=lf' | grep -cE 'w/crlf|w/mixed' || true)"
if [ "${crlf_count:-0}" -gt 0 ]; then
  echo "chart files are checked out as CRLF against this repo's eol=lf .gitattributes pin (an existing checkout from before the pin, or core.autocrlf=true on this machine). helm unittest snapshot hashes will not match until the working tree is re-checked out." >&2
  if ! git diff --quiet -- src/groundx helm 2>/dev/null || ! git diff --cached --quiet -- src/groundx helm 2>/dev/null; then
    echo "You have uncommitted changes under src/groundx or helm -- commit or stash them first, the fix below discards uncommitted edits to those paths:" >&2
  else
    echo "Fix:" >&2
  fi
  echo "  git ls-files -z -- src/groundx helm | xargs -0 rm -f && git checkout -- src/groundx helm" >&2
  exit 1
fi

# The Google-OCR tests render a credentials file that layout-ocr-credentials.yaml reads
# via .Files.Get. That file must NOT ship in the packaged chart (files/ is packaged), so
# generate a throwaway one for the duration of this gate and remove it on exit. The
# gcv-*.json name is git-ignored, so it can never be committed by accident. We refuse to
# overwrite a pre-existing file at that path and only ever delete files we created here,
# so a developer's own credential file at that path is never clobbered or removed.
OCR_TEST_CREDENTIALS="files/ocr/gcv-test.json"
layout_pvc_values=""
layout_pvc_render=""
opensearch_wrapper_values=""
ocr_generated_files=()
SNAPSHOT_STABILITY_HASHFILE="$(mktemp)"
cleanup() {
  if ((${#ocr_generated_files[@]})); then
    rm -f "${ocr_generated_files[@]}"
  fi
  rmdir src/groundx/files/ocr src/groundx/files helm/files/ocr helm/files 2>/dev/null || true
  rm -f "${layout_pvc_values}" "${layout_pvc_render}" "${opensearch_wrapper_values}" "${SNAPSHOT_STABILITY_HASHFILE}"
}
trap cleanup EXIT
for chart in src/groundx helm; do
  ocr_target="${chart}/${OCR_TEST_CREDENTIALS}"
  if [[ -e "${ocr_target}" ]]; then
    echo "Refusing to overwrite existing ${ocr_target}; remove it and re-run the gate." >&2
    exit 1
  fi
  mkdir -p "${chart}/files/ocr"
  cat > "${ocr_target}" <<'JSON'
{
  "type": "service_account",
  "project_id": "groundx-helm-test",
  "private_key_id": "test",
  "client_email": "test@groundx-helm-test.iam.gserviceaccount.com",
  "token_uri": "https://oauth2.googleapis.com/token"
}
JSON
  ocr_generated_files+=("${ocr_target}")
done

run_helm_unittest_and_verify_stability() {
  local marker_suffix="$1"; shift
  helm unittest "$@" src/groundx helm src/groundx/prereqs/kafka-cluster src/groundx/prereqs/storageclass
  echo "==> Verifying helm unittest ${marker_suffix}did not rewrite committed snapshots as a side effect (see GX-22)"
  "${PY}" .build/bin/verify-helm-snapshot-stability.py verify "${SNAPSHOT_STABILITY_HASHFILE}"
}

echo "==> Capturing snapshot state before running any Helm tooling (see GX-22)"
"${PY}" .build/bin/verify-helm-snapshot-stability.py capture "${SNAPSHOT_STABILITY_HASHFILE}"

echo "==> Linting Helm chart surfaces"
helm lint src/groundx
helm lint helm

echo "==> Verifying pinned helm-unittest plugin version"
"${PY}" .build/bin/verify-helm-unittest-plugin-version.py

echo "==> Verifying every guard-script test file is referenced in validate-helm.sh"
SELF_PATH="${ROOT_DIR}/.build/bin/validate-helm.sh"
for test_file in .build/tests/test_*.py; do
  base="$(basename "${test_file}")"
  grep -qF "${base}" "${SELF_PATH}" || { echo "orphaned guard-script test file not referenced in validate-helm.sh: ${base}" >&2; exit 1; }
done

echo "==> Verifying every helm unittest invocation is guarded (see GX-22)"
[[ "$(grep -cE '^[[:space:]]*helm unittest\b' "${SELF_PATH}")" == "1" ]] || { echo "expected exactly one guarded helm unittest invocation (inside run_helm_unittest_and_verify_stability) in validate-helm.sh" >&2; exit 1; }

echo "==> Running guard-script unit tests"
"${PY}" .build/tests/test_verify_helm_unittest_plugin_version.py
"${PY}" .build/tests/test_verify_helm_snapshot_stability.py
"${PY}" .build/tests/test_verify_storage_contract.py

echo "==> Running Helm unit tests"
run_helm_unittest_and_verify_stability ""

echo "==> Verifying Google OCR credentials rendering for both chart surfaces"
for chart in src/groundx helm; do
  # Enabled: the credentials Secret resource must actually render. --show-only isolates
  # that one resource, so this cannot be satisfied by the volume's mere reference to the
  # same name (both carry the -ocr-credentials-map token in a full render).
  ocr_configmap="$(helm template ocr-google "${chart}" -f "${SEARCH_CREDENTIALS}" -f src/groundx/tests/files/values.ocr-google.yaml --show-only templates/resources/layout-ocr-credentials.yaml 2>/dev/null || true)"
  if ! grep -q 'kind: Secret' <<<"${ocr_configmap}" || ! grep -q -- '-ocr-credentials-map' <<<"${ocr_configmap}"; then
    echo "${chart}: google OCR enabled render must create the -ocr-credentials-map Secret resource." >&2
    exit 1
  fi
  # ...and the celery Deployment must mount that Secret and hash it.
  ocr_enabled_render="$(helm template ocr-google "${chart}" -f "${SEARCH_CREDENTIALS}" -f src/groundx/tests/files/values.ocr-google.yaml)"
  for expected in "ocr-credentials-hash" "credentials-volume"; do
    if ! grep -q -- "${expected}" <<<"${ocr_enabled_render}"; then
      echo "${chart}: google OCR enabled render is missing expected evidence: ${expected}" >&2
      exit 1
    fi
  done
  # Disabled (credentials set, layout.ocr.enabled=false): the Secret resource must NOT
  # render (--show-only fails when the guard drops it to an empty document), and the
  # Deployment must NOT mount a Secret that is never created (the F5 must-not-mount case).
  if helm template ocr-google-disabled "${chart}" -f "${SEARCH_CREDENTIALS}" -f src/groundx/tests/files/values.ocr-google-disabled.yaml --show-only templates/resources/layout-ocr-credentials.yaml >/dev/null 2>&1; then
    echo "${chart}: google OCR disabled render must not create the -ocr-credentials-map Secret." >&2
    exit 1
  fi
  ocr_disabled_render="$(helm template ocr-google-disabled "${chart}" -f "${SEARCH_CREDENTIALS}" -f src/groundx/tests/files/values.ocr-google-disabled.yaml)"
  if grep -q -- "credentials-volume" <<<"${ocr_disabled_render}"; then
    echo "${chart}: google OCR disabled render must not mount a Secret that is never created." >&2
    exit 1
  fi
  mixed_worker_render="$(helm template ocr-google-mixed "${chart}" -f "${SEARCH_CREDENTIALS}" \
    -f src/groundx/tests/files/values.ocr-google.yaml \
    --set extract.enabled=true \
    --set extract.agent.enabled=true \
    --set extract.api.enabled=true \
    --set extract.download.enabled=true \
    --set extract.save.enabled=true \
    --set workspace.enabled=true \
    --set workspace.token=test-runner-token)"
  for unwanted in "extract-ocr-credentials-map" "workspace-ocr-credentials-map"; do
    if grep -q -- "${unwanted}" <<<"${mixed_worker_render}"; then
      echo "${chart}: packaged layout OCR credentials with extraction and workspace workers enabled must not reference ${unwanted}." >&2
      exit 1
    fi
  done
  for present in "name: extract-download" "name: extract-save" "name: workspace-workspace"; do
    if ! grep -q -- "${present}" <<<"${mixed_worker_render}"; then
      echo "${chart}: mixed-worker regression fixture must actually render ${present}, not vacuously pass by being disabled." >&2
      exit 1
    fi
  done
  for worker in layout-correct layout-map layout-ocr layout-process layout-save; do
    if ! worker="${worker}" yq -e '
      select(.kind == "Deployment" and .metadata.name == strenv(worker)) |
      (.spec.template.metadata.annotations."ocr-credentials-hash" // "" | test("^[0-9a-f]{64}$")) and
      ([.spec.template.spec.containers[0].volumeMounts[] | select(
        .name == "credentials-volume" and
        .mountPath == "/app/credentials.json" and
        .subPath == "credentials.json"
      )] | length == 1) and
      ([.spec.template.spec.volumes[] | select(
        .name == "credentials-volume" and
        .secret.secretName == "layout-ocr-credentials-map"
      )] | length == 1)
    ' <<<"${mixed_worker_render}" >/dev/null; then
      echo "${chart}: ${worker} must render with its OCR annotation, credentials mount and layout credentials Secret volume." >&2
      exit 1
    fi
  done
done

echo "==> Verifying shared Google credential isolation and rotation"
python - <<'PY'
import json
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

fixture = Path("src/groundx/tests/files/values.google-shared.yaml").resolve()
credentials = Path("src/groundx/tests/files/values.search-credentials.yaml").resolve()

def render(chart, *overrides):
    command = ["helm", "template", "shared-google", str(chart), "-f", str(credentials), "-f", str(fixture)]
    for override in overrides:
        command += ["--set", override]
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode:
        raise AssertionError(result.stderr)
    # Split rendered Kubernetes documents, not source templates. Snapshot tests
    # separately assert structured mounts, Secret keys and configuration paths.
    documents = {}
    for document in result.stdout.split("\n---\n"):
        kind = re.search(r"^kind: (.+)$", document, re.M)
        name = re.search(r"^metadata:\n  name: (.+)$", document, re.M)
        if kind and name:
            key = (kind[1], name[1])
            assert key not in documents, f"duplicate resource: {key}"
            documents[key] = document
    assert documents, "no rendered resources"
    return documents

for chart in (Path("src/groundx"), Path("helm")):
    shared = render(chart, "extract.enabled=true", "extract.agent.enabled=true", "extract.api.enabled=true", "extract.download.enabled=true", "extract.save.enabled=true", "workspace.enabled=true", "workspace.token=test-runner-token")
    assert ("Secret", "google-credentials") in shared
    assert ("Secret", "layout-ocr-credentials-map") not in shared
    for name in ("extract-agent", "extract-api", "extract-download", "extract-save"):
        assert ("Deployment", name) in shared
    assert ("Deployment", "workspace-workspace") in shared
    for (kind, name), document in shared.items():
        if (kind, name) != ("Secret", "google-credentials"):
            assert "groundx-helm-test" not in document, f"credential bytes leaked to {name}"
        if kind == "Deployment" and not (name.startswith("layout-") or name == "large-file-delivery"):
            assert not re.search(r'secretName: "?google-credentials"?(?:\s|$)', document), f"credential mounted in {name}"

    # Rotate only the fake file in a disposable copy; never rewrite operator files.
    with tempfile.TemporaryDirectory(prefix="groundx-google-rotation-") as temporary:
        copied = Path(temporary) / "chart"
        shutil.copytree(chart, copied)
        before = render(copied)
        credential = copied / "files/ocr/gcv-test.json"
        data = json.loads(credential.read_text())
        data["private_key_id"] = "rotated-test-key"
        credential.write_text(json.dumps(data))
        after = render(copied)
        assert before.keys() == after.keys()
        changed = {key for key in before if before[key] != after[key]}
        expected = {("Secret", "google-credentials")}
        expected.update(key for key in before if key[0] == "Deployment" and (key[1].startswith("layout-") or key[1] == "large-file-delivery") and re.search(r'secretName: "?google-credentials"?(?:\s|$)', before[key]))
        assert ("Deployment", "layout-ocr") in expected
        assert ("Deployment", "large-file-delivery") in expected
        assert changed == expected, f"{chart}: rotation changed {changed}, expected {expected}"

    for invalid in (
        "google.existingSecret=ambiguous-source",
        "google.secretKey=key-without-external-secret",
        "largeFileDeliver.credentials.operations-drive.secretName=ambiguous-source",
    ):
        result = subprocess.run(["helm", "template", "invalid-google", str(chart), "-f", str(credentials), "-f", str(fixture), "--set", invalid], capture_output=True, text=True)
        assert result.returncode and "schema" in result.stderr, f"accepted ambiguous credentials: {invalid}"
print("Shared Google credential isolation, rotation and schema checks passed")
PY

echo "==> Verifying extract-agent image settings validation"
expect_helm_template_failure() {
  local chart="$1"
  local expected="$2"
  shift 2

  local output
  local status
  set +e
  output="$(helm template invalid-image-settings "${chart}" -f "${SEARCH_CREDENTIALS}" -f src/groundx/values/extract/values.yaml "$@" 2>&1 >/dev/null)"
  status=$?
  set -e

  if [[ "${status}" -eq 0 ]]; then
    echo "Expected Helm render to fail for ${chart}: $*" >&2
    exit 1
  fi
  if [[ "${output}" != *"${expected}"* ]]; then
    echo "Helm render failed for ${chart}, but did not mention '${expected}'." >&2
    echo "${output}" >&2
    exit 1
  fi
}

for chart in src/groundx helm; do
  expect_helm_template_failure "${chart}" "imageTransport" --set extract.agent.imageTransport=auto
  expect_helm_template_failure "${chart}" "minLongEdgePx" --set extract.agent.targetLongEdgePx=899 --set extract.agent.minLongEdgePx=900
  expect_helm_template_failure "${chart}" "jpegQualities" --set-json extract.agent.jpegQualities='[96]'
  expect_helm_template_failure "${chart}" "maxImagePayloadBytes" --set extract.agent.maxImagePayloadBytes=0
  expect_helm_template_failure "${chart}" "workspace.api.ingress is enabled but workspace.api is not created" --set workspace.api.ingress.enabled=true
done

echo "==> Verifying optional FileAccess storage and ingress contracts on both chart surfaces"
for chart in src/groundx helm; do
  file_access_output="$(helm template private-files "${chart}" -f src/groundx/tests/files/values.file-access.yaml)"
  for expected in 'name: file-access' 'frontProxyTLSVerified: true' 'storageEndpoint: "https://store.internal.example.com:9443"' 'signingEndpoint: "https://s3.example.com"' 'uploadStorageEndpoint="https://store.internal.example.com:9443"' 'uploadPublicRead=False' 'name: file-store-credentials' 'secretName: "file-store-ca"' 'secretName: downloads-tls'; do
    if [[ "${file_access_output}" != *"${expected}"* ]]; then
      echo "${chart}: FileAccess render is missing ${expected}" >&2
      exit 1
    fi
  done
  post_process_output="$(helm template private-files "${chart}" -f src/groundx/tests/files/values.file-access.yaml -f src/groundx/tests/files/values.post-process.yaml)"
  if ! yq -e 'select(.kind == "Deployment" and .metadata.name == "post-process") | .spec.template.spec.containers[0].envFrom[] | select(.secretRef.name == "file-store-credentials")' <<<"${post_process_output}" >/dev/null; then
    echo "${chart}: post-process must receive the file-store-credentials Secret when FileAccess is enabled." >&2
    exit 1
  fi
  for gateway_ingress in true false; do
    for native_host in delivery origin; do
      if [[ "${gateway_ingress}" == false && "${native_host}" == origin ]]; then continue; fi
      expect_helm_template_failure "${chart}" "file.ingress host must not use a fileAccess delivery host" -f src/groundx/tests/files/values.file-access.yaml -f "src/groundx/tests/files/values.file-native-${native_host}.yaml" --set "fileAccess.ingress.enabled=${gateway_ingress}" --set fileAccess.ingress.hostName=origin.example.com
    done
  done
  for storage_endpoint in https://store.internal.example.com:9443 https://s3.example.com; do
    native_ingress_output="$(helm template native-files "${chart}" -f src/groundx/tests/files/values.file-access.yaml -f src/groundx/tests/files/values.file-native-signing.yaml --set fileAccess.ingress.enabled=false --set fileAccess.ingress.hostName=s3.example.com --set "fileAccess.storageEndpoint=${storage_endpoint}" -s templates/resources/ingress.yaml)"
    if [[ "${native_ingress_output}" != *'host: "s3.example.com"'* || "${native_ingress_output}" != *'name: minio'* || "${native_ingress_output}" != *'number: 9000'* || "${native_ingress_output}" != *'secretName: store-tls'* ]]; then
      echo "${chart}: native ingress must retain Service port 9000 and TLS independently of the private HTTPS endpoint port." >&2
      exit 1
    fi
  done
  expect_helm_template_failure "${chart}" "fileAccess.frontProxyTLSVerified must be true" -f src/groundx/tests/files/values.file-access.yaml --set fileAccess.frontProxyTLSVerified=false
  expect_helm_template_failure "${chart}" "fileAccess.originsPrivate must be true" -f src/groundx/tests/files/values.file-access.yaml --set extract.enabled=false --set fileAccess.originsPrivate=false
  expect_helm_template_failure "${chart}" "fileAccess.storageEndpoint must not use the delivery host" -f src/groundx/tests/files/values.file-access.yaml --set extract.enabled=false --set fileAccess.storageEndpoint=https://downloads.example.com
  expect_helm_template_failure "${chart}" "fileAccess.signingEndpoint must not use the delivery host" -f src/groundx/tests/files/values.file-access.yaml --set extract.enabled=false --set fileAccess.signingEndpoint=https://downloads.example.com
  expect_helm_template_failure "${chart}" "fileAccess.storageCredentialsSecretName is required" -f src/groundx/tests/files/values.file-access.yaml --set extract.enabled=false --set fileAccess.storageCredentialsSecretName=
  expect_helm_template_failure "${chart}" "extract.file.bucketName must match file.bucketName when fileAccess is enabled" -f src/groundx/tests/files/values.file-access.yaml --set extract.enabled=true --set extract.file.bucketName=extraction-output
  for inline_credential in file.username file.password file.token extract.file.username extract.file.password; do
    expect_helm_template_failure "${chart}" "${inline_credential} is ignored when fileAccess is enabled; remove it and use fileAccess.storageCredentialsSecretName or native S3 ambient credentials" -f src/groundx/tests/files/values.file-access.yaml --set extract.enabled=true --set "${inline_credential}=ignored-inline-value"
  done
done

echo "==> Verifying generated Ingress backend routing"
for chart in src/groundx helm; do
  ingress_output="$(helm template phoenix-check "${chart}" -f "${SEARCH_CREDENTIALS}" -f src/groundx/tests/files/values.phoenix.yaml -s templates/resources/ingress.yaml)"
  if [[ "${ingress_output}" != *"name: extract-api"* ]]; then
    echo "Expected ${chart} generated Ingress backend to name extract-api" >&2
    exit 1
  fi
  if [[ "${ingress_output}" != *"name: summary-api"* ]]; then
    echo "Expected ${chart} generated Ingress backend to name summary-api" >&2
    exit 1
  fi
done

echo "==> Verifying engine maxImages schema validation"
expect_helm_lint_failure() {
  local chart="$1"
  local expected_description="$2"
  local expected_regex="$3"
  shift 3

  local output
  local status
  set +e
  output="$(helm lint "${chart}" -f "${SEARCH_CREDENTIALS}" --set engines.default.engineId=test-engine "$@" 2>&1)"
  status=$?
  set -e

  if [[ "${status}" -eq 0 ]]; then
    echo "Expected Helm lint to fail for ${chart}: $*" >&2
    exit 1
  fi
  if [[ "${output}" != *"/engines/default/maxImages"* && "${output}" != *"engines.default.maxImages"* ]]; then
    echo "Helm lint failed for ${chart}, but did not mention engines.default.maxImages." >&2
    echo "${output}" >&2
    exit 1
  fi
  if [[ ! "${output}" =~ ${expected_regex} ]]; then
    echo "Helm lint failed for ${chart}, but did not mention ${expected_description}." >&2
    echo "${output}" >&2
    exit 1
  fi
}

for chart in src/groundx helm; do
  helm lint "${chart}" -f "${SEARCH_CREDENTIALS}" --set engines.default.engineId=test-engine --set-json engines.default.maxImages=null >/dev/null
  helm lint "${chart}" -f "${SEARCH_CREDENTIALS}" --set engines.default.engineId=test-engine --set engines.default.maxImages=30 >/dev/null
  expect_helm_lint_failure "${chart}" "a minimum-value failure" "greater than or equal to 1|minimum: got -?[0-9]+, want 1" --set engines.default.maxImages=0
  expect_helm_lint_failure "${chart}" "a minimum-value failure" "greater than or equal to 1|minimum: got -?[0-9]+, want 1" --set engines.default.maxImages=-1
  expect_helm_lint_failure "${chart}" "an invalid-type failure" "Invalid type|Expected:.*integer|got string, want null or integer" --set engines.default.maxImages=many
done

echo "==> Verifying layout inference PVC schema validation"
layout_pvc_values="$(mktemp)"
layout_pvc_render="$(mktemp)"
cat > "${layout_pvc_values}" <<'YAML'
layout:
  inference:
    pvc:
      access: ReadWriteMany
      capacity: 20Gi
      class: eyelevel-efs
      name: layout-model-efs
    replicas:
      desired: 2
YAML

for chart in src/groundx helm; do
  helm lint "${chart}" -f "${SEARCH_CREDENTIALS}" -f "${layout_pvc_values}" >/dev/null
  helm template layout-pvc "${chart}" -f "${SEARCH_CREDENTIALS}" -f "${layout_pvc_values}" > "${layout_pvc_render}"
  for expected in \
    "claimName: layout-model-efs" \
    "storageClassName: eyelevel-efs" \
    "storage: 20Gi" \
    "ReadWriteMany"; do
    if ! grep -q "${expected}" "${layout_pvc_render}"; then
      echo "Rendered ${chart} output did not contain expected layout PVC evidence: ${expected}" >&2
      exit 1
    fi
  done
done

echo "==> Verifying disruption budgets and spread render on all 30 workloads"
drain_flags=(--kube-version 1.35.0 --set extract.agent.replicas.min=6 --set extract.agent.replicas.desired=2
  --set extract.api.replicas.min=0 --set extract.api.replicas.desired=3
  --set extract.save.replicas.min=0 --set extract.save.replicas.desired=0
  --set cluster.hpa=true --set cluster.hpaUpCooldown=30 --set extract.enabled=true --set workspace.enabled=true --set workspace.token=test-runner-token)
for svc in extract.agent extract.api extract.download extract.save layout.api layout.correct layout.inference layout.map layout.ocr layout.process layout.save ranker.api ranker.inference summary.api summary.inference workspace.api workspace.cleanup workspace.command workspace.provision workspace.publish workspace.workspace groundx largeFileDeliver layoutWebhook metrics preProcess process queue summaryClient upload; do
  [[ "${svc}" == largeFileDeliver ]] || drain_flags+=(--set "${svc}.enabled=true")
  if [[ "${svc}" != metrics && "${svc}" != largeFileDeliver ]]; then
    drain_flags+=(--set "${svc}.replicas.upCooldown=45" --set "${svc}.replicas.target=2")
  fi
  drain_flags+=(--set "${svc}.disruptionBudget.enabled=true" \
    --set-json "${svc}.topologySpreadConstraints=[{\"maxSkew\":1,\"topologyKey\":\"kubernetes.io/hostname\",\"whenUnsatisfiable\":\"ScheduleAnyway\",\"labelSelector\":{\"matchLabels\":{\"app\":\"x\"}}}]")
done
for chart in src/groundx helm; do
  drain_render="$(helm template drain-all "${chart}" -f src/groundx/tests/files/values.large-file.yaml -f "${SEARCH_CREDENTIALS}" "${drain_flags[@]}")"
  targets="$(yq -N 'select(.kind == "HorizontalPodAutoscaler") | .spec.scaleTargetRef.name' <<<"${drain_render}" | sort)"
  unpinned="$(yq -N 'select(.kind == "Deployment" and (.spec | has("replicas") | not)) | .metadata.name' <<<"${drain_render}" | sort)"
  if [[ "$(grep -c . <<<"${targets}")" != 28 || "${targets}" != "${unpinned}" ]]; then
    echo "${chart}: only the 28 HPA targets should omit spec.replicas" >&2
    exit 1
  fi
  limits="$(yq -N 'select(.kind == "Deployment" and .metadata.name == "metrics") |
    .spec.template.spec.containers[0].env[] | select(.name == "HPA_SCALE_UP") | .value' <<<"${drain_render}")"
  if [[ "$(yq -N 'keys | .[]' <<<"${limits}" | sort)" != "${targets}" ]] ||
     ! yq -e '.extract-agent.step == 6 and .extract-api.step == 3 and .extract-save.step == 1 and
       ([.[] | select(.target == 2)] | length == 28)' <<<"${limits}" >/dev/null; then
    echo "${chart}: expected one scale-up step and target per autoscaler" >&2
    exit 1
  fi
  if ! yq ea -e '[select(.kind == "HorizontalPodAutoscaler") |
    select(.spec.metrics[0].external.target.value == 2 and .spec.behavior.scaleUp.tolerance == "0") | .spec.behavior.scaleUp |
    select(.stabilizationWindowSeconds == 45 and .policies[0].periodSeconds == 45 and .policies[1].periodSeconds == 45)] |
    length == 28' <<<"${drain_render}" >/dev/null; then
    echo "${chart}: expected all 28 autoscalers to use the service target and scale-up interval" >&2
    exit 1
  fi
  if ! yq ea -e '[select(.kind == "HorizontalPodAutoscaler") | .spec.metrics[].external |
    select((.metric.name | test(":task$")) and .target.type == "AverageValue" and .target.averageValue == 2 and (.target | has("value") | not))] |
    length == 13' <<<"${drain_render}" >/dev/null; then
    echo "${chart}: expected all 13 Celery queue metrics to use the per-pod target" >&2
    exit 1
  fi
  drain_pdbs="$(grep -c '^kind: PodDisruptionBudget$' <<<"${drain_render}" || true)"
  drain_spreads="$(grep -c '^      topologySpreadConstraints:$' <<<"${drain_render}" || true)"
  if [[ "${drain_pdbs}" != "30" || "${drain_spreads}" != "30" ]]; then
    echo "${chart}: expected 30 PodDisruptionBudgets and 30 pod specs with topologySpreadConstraints, got ${drain_pdbs} and ${drain_spreads}." >&2
    exit 1
  fi
done

echo "==> Verifying deprecated compatibility values contract"
python - <<'PY'
import json
from pathlib import Path

for chart in (Path("src/groundx"), Path("helm")):
    schema = json.loads((chart / "values.schema.json").read_text())
    cluster = schema["properties"]["cluster"]["properties"]
    fields = {
        "cluster.hasMig": cluster["hasMig"],
        "cluster.tls.existingSecret": cluster["tls"]["properties"]["existingSecret"],
    }
    for path, field in fields.items():
        if field.get("deprecated") is not True:
            raise SystemExit(f"{chart}: {path} must be marked deprecated")
        description = field.get("description", "").lower()
        if "accepted for compatibility" not in description or "does not change rendered resources" not in description:
            raise SystemExit(f"{chart}: {path} must describe its inert compatibility behavior")
PY

for chart in src/groundx helm; do
  if ! diff -q \
    <(helm template deprecated-values "${chart}" -f "${SEARCH_CREDENTIALS}") \
    <(helm template deprecated-values "${chart}" -f "${SEARCH_CREDENTIALS}" --set cluster.hasMig=true) \
    >/dev/null; then
    echo "${chart}: cluster.hasMig must remain an inert compatibility field in 0.2.7." >&2
    exit 1
  fi
  if ! diff -q \
    <(helm template deprecated-values "${chart}" -f "${SEARCH_CREDENTIALS}") \
    <(helm template deprecated-values "${chart}" -f "${SEARCH_CREDENTIALS}" --set cluster.tls.existingSecret=legacy-tls) \
    >/dev/null; then
    echo "${chart}: cluster.tls.existingSecret must remain an inert compatibility field in 0.2.7." >&2
    exit 1
  fi
done

if grep -R -q 'define "groundx\.hasMig"' \
  src/groundx/templates helm/templates; then
  echo "The current chart must not retain an unused groundx.hasMig helper." >&2
  exit 1
fi
if grep -R -q '\.Values\.tls\|cluster\.tls\.existingSecret' \
  src/groundx/templates/NOTES.txt helm/templates/NOTES.txt; then
  echo "Helm notes must not claim unsupported TLS Secret behavior." >&2
  exit 1
fi

echo "==> Verifying Helm snapshots did not silently drop empty renders"
python .build/tests/test_verify_helm_snapshots.py
python .build/bin/verify-helm-snapshots.py

echo "==> Verifying workspace chart contract"
python .build/bin/verify-workspace-chart.py

echo "==> Verifying storage contract"
python .build/bin/verify-storage-contract.py

echo "==> Verifying backing-service settings and kafka-cluster renders accept the eyelevel_node and node labels"
"${PY}" - . <<'NODE_PLACEMENT'
import json
import subprocess
import sys
import tempfile
from pathlib import Path

VALUES_DIRS = ("src/groundx/values", "helm/values")
KAFKA_CHARTS = ("src/groundx/prereqs/kafka-cluster", "helm/prereqs/kafka-cluster")
LABEL_KEYS = {"node", "eyelevel_node"}


def parse(text, label):
    result = subprocess.run(["yq", "ea", "-o=json", "-I=0", "[.]", "-"], input=text, capture_output=True, text=True)
    if result.returncode:
        raise RuntimeError(f"{label}: yq could not parse it: {result.stderr.strip()}")
    return [document for document in json.loads(result.stdout) if document is not None]


def keys_of(term):
    return {item.get("key") for item in (term or {}).get("matchExpressions") or [] if isinstance(item, dict)}


def label_term(term):
    expressions = (term or {}).get("matchExpressions") or []
    if (term or {}).get("matchFields") or len(expressions) != 1 or not isinstance(expressions[0], dict):
        return None
    expression = expressions[0]
    values = expression.get("values")
    if expression.get("key") not in LABEL_KEYS or expression.get("operator") != "In" or not isinstance(values, list) or not values:
        return None
    return expression["key"], frozenset(map(str, values))


def violations(node, location, path=""):
    found = []
    if isinstance(node, dict):
        for key, value in node.items():
            child = f"{path}.{key}"
            if key == "nodeSelector" and isinstance(value, dict) and set(value) & LABEL_KEYS:
                found.append(f"{location}: {child} requires the {' and '.join(sorted(set(value) & LABEL_KEYS))} label")
            if key == "nodeSelectorTerms" and isinstance(value, list):
                if any(keys_of(term) & LABEL_KEYS for term in value):
                    pairs = {label_term(term) for term in value} - {None}
                    if not any(("node", values) in pairs for label, values in pairs if label == "eyelevel_node"):
                        found.append(f"{location}: {child} has no eyelevel_node In term and node In term with the same values, each naming only that label")
            found.extend(violations(value, location, child))
    elif isinstance(node, list):
        for index, value in enumerate(node):
            found.extend(violations(value, location, f"{path}[{index}]"))
    return found


def scan(root):
    failures, inspected = [], 0
    for directory in VALUES_DIRS:
        files = sorted((root / directory).rglob("*.yaml"))
        if not files:
            failures.append(f"{directory}: inspected 0 values files")
        for path in files:
            inspected += 1
            location = str(path.relative_to(root))
            try:
                for document in parse(path.read_text(encoding="utf-8"), location):
                    failures.extend(violations(document, location))
            except (OSError, RuntimeError, ValueError) as exc:
                failures.append(str(exc))
    for chart in KAFKA_CHARTS:
        try:
            result = subprocess.run(["helm", "template", "node-placement", str(root / chart)], capture_output=True, text=True)
            if result.returncode:
                raise RuntimeError(f"{chart}: helm template failed: {result.stderr.strip()}")
            documents = parse(result.stdout, f"{chart} render")
            if not any(isinstance(document, dict) and document.get("kind") == "Kafka" for document in documents):
                raise RuntimeError(f"{chart}: render contains no Kafka resource")
            for document in documents:
                failures.extend(violations(document, f"{chart} default render"))
        except (OSError, RuntimeError, ValueError) as exc:
            failures.append(str(exc))
    return inspected, failures


def term(*keys, operator="In", values=("eyelevel-cpu-only",)):
    return {"matchExpressions": [{"key": key, "operator": operator, "values": list(values)} for key in keys]}


def terms(*items):
    return {"affinity": {"nodeAffinity": {"requiredDuringSchedulingIgnoredDuringExecution": {"nodeSelectorTerms": list(items)}}}}


rejected = {
    "node-only nodeSelector in a pool": {"objectStore": {"pools": [{"nodeSelector": {"node": "eyelevel-cpu-only"}}]}},
    "eyelevel_node-only nodeSelector": {"nodeSelector": {"eyelevel_node": "eyelevel-cpu-only"}},
    "single node term": terms(term("node")),
    "single eyelevel_node term": terms(term("eyelevel_node")),
    "one term requiring both labels": terms(term("node", "eyelevel_node")),
    "terms with different values": terms(term("node", values=("eyelevel-cpu",)), term("eyelevel_node")),
    "a NotIn term": terms(term("node"), term("eyelevel_node", operator="NotIn")),
    "an eyelevel_node term that also has matchFields": terms(
        term("node"),
        {**term("eyelevel_node"), "matchFields": [{"key": "metadata.name", "operator": "In", "values": ["x"]}]},
    ),
}
accepted = {
    "either-label terms": terms(term("node"), term("eyelevel_node")),
    "Kafka chart node value key, node toleration and a nodeSelector on another label": {
        "node": "eyelevel-cpu",
        "nodeSelector": {"kubernetes.io/arch": "amd64"},
        "tolerations": [{"key": "node", "value": "eyelevel-cpu-only", "effect": "NoSchedule"}],
    },
}
for name, document in rejected.items():
    if len(violations(parse(json.dumps(document), name)[0], name)) != 1:
        raise SystemExit(f"node placement self-test: {name} must be rejected")
for name, document in accepted.items():
    if violations(parse(json.dumps(document), name)[0], name):
        raise SystemExit(f"node placement self-test: {name} must be accepted")
with tempfile.TemporaryDirectory() as empty:
    for directory in VALUES_DIRS:
        (Path(empty) / directory).mkdir(parents=True)
    _, empty_failures = scan(Path(empty))
    if not any("inspected 0 values files" in failure for failure in empty_failures):
        raise SystemExit("node placement self-test: an empty values tree must fail")

inspected, failures = scan(Path(sys.argv[1]))
if failures:
    print("Node placement verification failed.", file=sys.stderr)
    for failure in failures:
        print(f"- {failure}", file=sys.stderr)
    raise SystemExit(1)
print(f"Node placement: {inspected} values files and {len(KAFKA_CHARTS)} kafka-cluster renders accept the eyelevel_node and node labels")
NODE_PLACEMENT

echo "==> Verifying src/groundx and helm/ probe-timing mirror stay in sync"
bash src/groundx/tests/files/verify-probe-mirror-drift.sh

echo "==> Verifying the OpenSearch TLS seed values and the wrapper values"
bash src/groundx/tests/files/verify-opensearch-tls-values.sh
opensearch_wrapper_values="$(mktemp)"
yq '.operator' src/opensearch/values.yaml > "${opensearch_wrapper_values}"
bash src/groundx/tests/files/verify-opensearch-tls-values.sh "${opensearch_wrapper_values}"

echo "==> Verifying the Percona seed values run strict mode MASTER"
yq -e '.pxc.configuration == "[mysqld]\npxc_strict_mode=MASTER\n"' src/groundx/values/percona/values.cluster.yaml >/dev/null || { echo "src/groundx/values/percona/values.cluster.yaml: pxc.configuration must be exactly [mysqld] then pxc_strict_mode=MASTER" >&2; exit 1; }

echo "==> Rendering workspace chart fixtures"
helm template workspace-contract src/groundx \
  -f "${SEARCH_CREDENTIALS}" \
  -f src/groundx/tests/files/values.workspace.yaml \
  -f src/groundx/tests/files/values.workspace-metrics.yaml \
  >/dev/null
helm template workspace-contract helm \
  -f "${SEARCH_CREDENTIALS}" \
  -f src/groundx/tests/files/values.workspace.yaml \
  -f src/groundx/tests/files/values.workspace-metrics.yaml \
  >/dev/null

echo "==> Validating workspace smoke/E2E script syntax and wording"
bash -n .build/bin/smoke-workspace-runner.sh
bash -n .build/bin/workspace-runner-git-e2e.sh
bash -n .build/bin/workspace-runner-file-api-e2e.sh
if grep -R --exclude='validate-helm.sh' "workspace-runner-e2e\\.sh" README.md .build/bin src helm >/dev/null 2>&1; then
  echo "Workspace docs/scripts must use the split git/file-api E2E entrypoints, not workspace-runner-e2e.sh." >&2
  exit 1
fi
if grep -R "pull request creatio[n]\\|merge the managed P[R]" README.md .build/bin >/dev/null 2>&1; then
  echo "Workspace docs/scripts must describe publish as CI/CD, not PR/MR creation." >&2
  exit 1
fi

if [[ "${RUN_JUNIT}" == "1" ]]; then
  echo "==> Writing Helm unittest JUnit report"
  mkdir -p reports
  run_helm_unittest_and_verify_stability "(--junit) " -o junit --output-file reports/helm-unittest.xml
fi

echo "==> Checking diff whitespace"
echo "==> Verifying database upgrade hook ships identically"
cmp src/groundx/templates/app/schema-migration.yaml helm/templates/app/schema-migration.yaml
expect_migration_job_limits() {
  local chart="$1"
  local expected="$2"
  shift 2

  local rendered
  local actual
  rendered="$(helm template schema-upgrade "${chart}" -f "${SEARCH_CREDENTIALS}" --is-upgrade -f src/groundx/values/minikube/values.yaml "$@")"
  actual="$(yq -N 'select(.kind == "Job" and .metadata.name == "schema-upgrade-schema-migration") | (.spec.activeDeadlineSeconds | tostring) + " " + (.spec.backoffLimit | tostring)' <<<"${rendered}")"
  if [[ "${actual}" != "${expected}" ]]; then
    echo "${chart}: migration Job deadline and retry count were '${actual}', expected '${expected}' ($*)" >&2
    exit 1
  fi
}

expect_migration_hooks() {
  local chart="$1"
  local expected="$2"
  shift 2

  local rendered
  local actual
  rendered="$(helm template schema-upgrade "${chart}" -f "${SEARCH_CREDENTIALS}" -f src/groundx/values/minikube/values.yaml "$@")"
  actual="$(yq -N 'select(.metadata.name == "schema-upgrade-schema-migration") | .kind + ":" + .metadata.annotations["helm.sh/hook"]' <<<"${rendered}" | sort | paste -sd ' ' -)"
  if [[ "${actual}" != "${expected}" ]]; then
    echo "${chart}: migration hooks without --is-upgrade were '${actual}', expected '${expected}' ($*)" >&2
    exit 1
  fi
}

for chart in src/groundx helm; do
  expect_migration_job_limits "${chart}" "3600 2"
  expect_migration_job_limits "${chart}" "7200 0" --set groundx.migration.activeDeadlineSeconds=7200 --set groundx.migration.backoffLimit=0
  expect_migration_hooks "${chart}" "Job:pre-upgrade Secret:pre-upgrade" --set groundx.migration.gitOps=true
  expect_migration_hooks "${chart}" ""
  expect_helm_template_failure "${chart}" "at '/groundx/migration/activeDeadlineSeconds': minimum: got 0, want 1" --set groundx.migration.activeDeadlineSeconds=0
  expect_helm_template_failure "${chart}" "at '/groundx/migration/backoffLimit': minimum: got -1, want 0" --set groundx.migration.backoffLimit=-1
done

git diff --check

echo "==> Helm chart checks passed"
