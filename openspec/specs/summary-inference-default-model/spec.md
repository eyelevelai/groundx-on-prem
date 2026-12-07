# summary-inference-default-model Specification

## Purpose
Define the default model, model storage, and compatibility checks for self-hosted summary inference.

## Requirements
### Requirement: The default self-hosted summary model is Gemma 4 E4B
The chart SHALL default `summary.inference.model.name` to `google/gemma-4-E4B-it`, and the
operator's default local engine SHALL use the same model id.

**Contract polarity: finalize success**: the summary-inference image starts Gemma 4 E4B; it no
longer starts Gemma 3.

#### Scenario: Default model in rendered config
- **WHEN** the chart is rendered with the default values
- **THEN** `config_models.py` sets `name = "google/gemma-4-E4B-it"`, and the local engine's `engineID` is `google/gemma-4-E4B-it`

### Requirement: The summary model archive carries the default model
The summary `download-model` init container SHALL download the Gemma 4 E4B archive
`g4e4b-120126` (parts `00` to `02`) from `upload.groundx.ai/summary/model/current/`, and the
operator's summary chart SHALL download the same archive. The archive SHALL hold the
Hugging Face cache of `google/gemma-4-E4B-it`, because summary-inference runs with
`HF_HUB_OFFLINE=1` and can only load a model that is already in its cache. The default summary
model claim SHALL be `summary-model-40gi` with `40Gi`, because the download needs about 29 GB while
it unpacks. A claim name the user sets SHALL keep the `20Gi` default unless they also set a
capacity.

**Contract polarity: finalize success**: a fresh install, or an upgrade that writes a new
completion marker, finds Gemma 4 E4B in the cache and loads it without network access.

#### Scenario: Default claim holds the download
- **WHEN** the chart is rendered with the default values
- **THEN** the summary model claim is `summary-model-40gi` with `40Gi`, and the summary pods mount it

#### Scenario: A claim name the user set keeps its size
- **WHEN** the chart is rendered with `summary.inference.pvc.name` set and `summary.inference.pvc.capacity` unset
- **THEN** that claim requests `20Gi`, as before, so an upgrade does not resize an existing claim

#### Scenario: Download container fetches the Gemma 4 archive
- **WHEN** the chart is rendered with the default values
- **THEN** the summary `download-model` init container fetches `g4e4b-120126.tar.gz.part.00`, `01` and `02` and writes `complete.g4e4b-120126`

### Requirement: Rendering fails on a Gemma 3 summary model
When the self-hosted summary inference is deployed, the chart SHALL fail to render if
`summary.inference.model.name` contains `gemma-3` (ignoring case). The message SHALL name the
value to set (`google/gemma-4-E4B-it`) or say to remove it. When the self-hosted summary
inference is not deployed, the value SHALL NOT be checked.

**Contract polarity: reject before state**: a Gemma 3 name deploys a summary-inference pod that
crash-loops at model load; failing at render stops the upgrade before anything changes.

#### Scenario: Gemma 3 model rejected
- **WHEN** the chart is rendered with `summary.inference.model.name: google/gemma-3-4b-it`
- **THEN** rendering fails with a message containing `google/gemma-4-E4B-it`

#### Scenario: Not checked without self-hosted summary inference
- **WHEN** the chart is rendered with `summary.inference.enabled: false` and `summary.inference.model.name: google/gemma-3-4b-it`
- **THEN** rendering succeeds
