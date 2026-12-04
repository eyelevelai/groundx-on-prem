# Tasks

Checks run from the repository root with `GX_ON_PREM_HELM` set to helm v3.19.0.

- [x] 1. Add `layout.ocr.tableRecoveryEnabled` to `src/groundx`: schema, helper, `config.py` line and the `values.yaml` comment.
      check: `"${GX_ON_PREM_HELM:?}" template t src/groundx -f src/groundx/tests/files/values.search-credentials.yaml --set layout.ocr.tableRecoveryEnabled=true -s templates/resources/layout-config-py.yaml | grep -c '^        ocrTableRecoveryEnabled=True,$'`
- [x] 2. Copy the four changed files into `helm/` unchanged.
      check: `grep -q tableRecoveryEnabled helm/values.schema.json && for f in templates/_helpers/app/layout-ocr.tpl templates/resources/layout-config-py.yaml values.schema.json values.yaml; do cmp "src/groundx/$f" "helm/$f" || exit 1; done`
- [x] 3. Add helm-unittest cases beside the `layout.ocr.timeout` cases: `true` renders `ocrTableRecoveryEnabled=True,`; a string value fails schema validation. Patch the affected snapshots in their own commit (new `False` line and changed `config-hash` values only).
      check: `d=$(mktemp -d) && mkdir -p "$d/src/groundx/files/ocr" && cp sample.values.yaml "$d/" && cp -R src/groundx/. "$d/src/groundx/" && python3 -c 'import json,sys;json.dump({"type":"service_account","project_id":"groundx-helm-test","private_key_id":"test","client_email":"test@groundx-helm-test.iam.gserviceaccount.com","token_uri":"https://oauth2.googleapis.com/token"},sys.stdout,indent=2);print()' > "$d/src/groundx/files/ocr/gcv-test.json" && "${GX_ON_PREM_HELM:?}" unittest -f tests/resources_test.yaml "$d/src/groundx"`
- [x] 4. Pass the full Helm gate.
      check: n/a — `.build/bin/validate-helm.sh` executes a file in this privileged repo, so it is run by hand and by the pre-push hook, not by a task check.
- [x] 5. Prove the wiring: the rendered `config.py`, loaded as Python, gives `env["ocrTableRecoveryEnabled"]` as `False` by default and `True` when set.
      check: n/a — evidence run outside the repository; raw output saved with the GX-187 engineering record.
