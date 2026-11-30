## 1. Default model and guard

- [x] 1.1 Default `summary.inference.model.name` to `google/gemma-4-E4B-it` in `src/groundx` and the `helm/` mirror, and fail rendering on a Gemma 3 name when the self-hosted summary inference is deployed
  check: cd src/groundx && helm unittest -f 'tests/summary_model_test.yaml' .
- [x] 1.2 Use `google/gemma-4-E4B-it` in the operator's default engine
  check: grep -q 'engineID *= "google/gemma-4-E4B-it"' terraform/groundx-operator/operator/variables.tf
- [x] 1.3 The chart's helm mirror matches `src/groundx` for the changed helper
  check: diff src/groundx/templates/_helpers/app/summary-inference.tpl helm/templates/_helpers/app/summary-inference.tpl && grep -q 'gemma-4-E4B-it' helm/templates/_helpers/app/summary-inference.tpl

## 2. Docs

- [x] 2.1 Add the Gemma 4 upgrade note to `docs/upgrades.md`
  check: grep -q 'google/gemma-4-E4B-it' docs/upgrades.md
- [x] 2.2 Re-check the 24 GB block on a `g5.2xlarge` with Gemma 4 E4B and update its tested scope
  check: n/a — GPU run recorded in engineering-context#248; the doc text follows its result
