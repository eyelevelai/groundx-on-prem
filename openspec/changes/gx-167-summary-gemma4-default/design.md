## Decisions

- **Guard in its own helper, `groundx.summary.inference.model.validate`, included at the top of `config-models.yaml`.**
  - `config-models.yaml` is the ConfigMap that hands the model name to the summary worker, and it renders whenever summary inference is deployed.
  - The check cannot sit in `groundx.summary.inference.model.name`: `groundx.summary.create` reads the model name through `engines.tpl`, so calling `groundx.summary.inference.create` from there recurses.
- **Check only when `groundx.summary.inference.create` is true.** Without the self-hosted summary inference, the name is not loaded by any pod here.
- **Match `gemma-3` case-insensitively**, which covers `google/gemma-3-*` and ungated copies such as `unsloth/gemma-3-4b-it`.
- **The unused operator vLLM chart stays as is.** `terraform/groundx-operator/modules/summary/inference/vllm` is not referenced by any Terraform and runs its own `vllm:latest` server, so changing only its model would leave it inconsistent.
- **New model archive, not an online download.** summary-inference keeps `HF_HUB_OFFLINE=1` so air-gapped installs keep working. The chart points at a new archive name, `g4e4b-120126`, and the Gemma 3 archives stay where they are, so a running install on an older chart is unaffected. The operator's summary chart moves too, because its default engine is now Gemma 4 E4B. The unused operator vLLM chart still names `g34b`, for the reason below.
- **New default claim, `summary-model-g4e4b` at 40Gi.** The download holds the 12.3 GB archive and the 16 GB unpacked model at once, about 29 GB, which does not fit in the old 20Gi claim on storage that enforces claim size. Raising the size of the existing claim needs volume expansion, which many storage classes, including typical EFS classes, do not allow, so the upgrade would fail. A new claim name avoids resizing: Helm creates it and removes the old claim with its Gemma 3 files. A claim name the user set keeps 20Gi for the same reason. The operator's summary claim follows.
- **No sizing change.** The spike measured the default shape (2 × 0.48 on a 48 GB L40S) at 43.7 GB. The 24 GB block was tested on an A10G with Gemma 3 only. Re-run on a `g5.2xlarge` with Gemma 4 E4B (engineering-context#248, `evidence/a10g-gemma4/`), one copy at 0.9 loaded on the first attempt and used 19.9 of 23 GB, so its values stay and only its tested scope changes.

## Risks

- Gemma 4 E4B needs about 2.6 GB more GPU memory per copy than Gemma 3 4B, and has less KV cache: 5.6 vs 9.2 GiB at 0.48 on 48 GB.
- An install that overrides the image to an old summary-inference tag with the new default model may not start. The release ships the new chart with an image carrying the ai-server change.
