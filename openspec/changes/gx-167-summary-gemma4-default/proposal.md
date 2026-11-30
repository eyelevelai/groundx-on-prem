## Why

Freshly built `summary-inference` images cannot start Gemma 3: transformers 5.23 and newer reject the start-up call vLLM 0.28.0 makes for it. Ben rejected exact pins and approved moving the self-hosted default to Gemma 4 E4B (GX-167, 2026-11-29). ai-server's change (EyeLevel-ai/ai-server#99) makes the image start Gemma 4 E4B with no pins.

In a GPU spike (engineering-context#248, `evidence/spike-gemma4/`), two Gemma 4 E4B copies at the chart's default `deviceUtilize: 0.48` loaded on one 48 GB L40S (g6e.xlarge) and used 43.7 GB. The chart's default node and sizing therefore stay as they are.

## What Changes

- The default `summary.inference.model.name` becomes `google/gemma-4-E4B-it`:
  - in the chart (`src/groundx` and its `helm/` mirror);
  - in the operator's default engine (`operator/variables.tf`).
- Extraction's local engine follows, since it reads the same value.
- When the self-hosted summary inference is deployed and `summary.inference.model.name` names a Gemma 3 model, rendering fails with a message that says what to set instead. Without the guard, the upgrade would deploy and summary-inference would crash-loop.
- `docs/upgrades.md` adds an upgrade note for existing values that set Gemma 3, and the GPU memory difference.
- The 24 GB section is re-checked on an A10G (`g5.2xlarge`) with Gemma 4 E4B before it changes.

Backward compatibility and rollback:
- Installs that leave the model unset get Gemma 4 E4B on upgrade; the model downloads once on first start.
- Installs that set a Gemma 3 model stop at render time until they change it.
- The chart default needs a summary-inference image carrying the ai-server change.
- Rollback: the previous chart with the previous image.

## Capabilities

### New Capabilities

- `summary-inference-default-model`: the default self-hosted summary model and the Gemma 3 guard.

### Modified Capabilities

None. The 24 GB sizing values in `summary-inference-gpu-sizing` change only if the A10G re-check needs it, and then in this change.

## Impact

- Chart: `templates/_helpers/app/summary-inference.tpl` and `templates/resources/config-models.yaml` (src + helm), helm tests and snapshots, test fixture `tests/files/values.metadata.yaml`.
- Operator: `terraform/groundx-operator/operator/variables.tf`. The `modules/summary/inference/vllm` chart is not referenced by any Terraform and runs its own vLLM server image, so it is left unchanged.
- Docs: `docs/upgrades.md`.
