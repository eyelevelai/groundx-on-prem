## 1. Default model and guard

- [x] 1.1 Default `summary.inference.model.name` to `google/gemma-4-E4B-it` in `src/groundx` and the `helm/` mirror, and fail rendering on a Gemma 3 name when the self-hosted summary inference is deployed
  check: cd src/groundx && helm unittest -f 'tests/summary_model_test.yaml' .
- [x] 1.2 Use `google/gemma-4-E4B-it` in the operator's default engine
  check: grep -q 'engineID *= "google/gemma-4-E4B-it"' terraform/groundx-operator/operator/variables.tf
- [x] 1.3 The chart's helm mirror matches `src/groundx` for the changed helper
  check: diff src/groundx/templates/_helpers/app/summary-inference.tpl helm/templates/_helpers/app/summary-inference.tpl && grep -q 'gemma-4-E4B-it' helm/templates/_helpers/app/summary-inference.tpl

- [x] 1.4 Download the Gemma 4 E4B archive `g4e4b-120126` (parts `00` to `02`) in the summary `download-model` init container (`src/groundx`, `helm/`) and the operator's summary chart
  check: grep -q '"modelVersion"   ("g4e4b-120126")' src/groundx/templates/_helpers/app/summary-inference.tpl && grep -q '"modelParts"     ("00 01 02")' helm/templates/_helpers/app/summary-inference.tpl && grep -q 'complete.g4e4b-120126' terraform/groundx-operator/modules/summary/inference/helm_chart/templates/deployment.yaml
- [x] 1.6 Default summary model claim `summary-model-g4e4b` at `40Gi` (`src/groundx`, `helm/`, operator); a user-set claim name keeps `20Gi`
  check: cd src/groundx && helm unittest -f 'tests/summary_model_test.yaml' .
- [ ] 1.5 Publish the archive on `upload.groundx.ai`
  check: for p in 00 01 02; do curl -sfI "https://upload.groundx.ai/summary/model/current/g4e4b-120126.tar.gz.part.$p" >/dev/null || exit 1; done

## 2. Docs

- [x] 2.1 Add the Gemma 4 upgrade note to `docs/upgrades.md`
  check: grep -q 'google/gemma-4-E4B-it' docs/upgrades.md
- [x] 2.2 Re-check the 24 GB block on a `g5.2xlarge` with Gemma 4 E4B and update its tested scope
  check: n/a — GPU run recorded in engineering-context#248; the doc text follows its result
