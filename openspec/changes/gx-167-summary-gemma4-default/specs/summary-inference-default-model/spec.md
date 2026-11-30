## ADDED Requirements

### Requirement: The default self-hosted summary model is Gemma 4 E4B
The chart SHALL default `summary.inference.model.name` to `google/gemma-4-E4B-it`, and the
operator's default local engine SHALL use the same model id.

**Contract polarity: finalize success**: the summary-inference image starts Gemma 4 E4B; it no
longer starts Gemma 3.

#### Scenario: Default model in rendered config
- **WHEN** the chart is rendered with the default values
- **THEN** `config_models.py` sets `name = "google/gemma-4-E4B-it"`, and the local engine's `engineID` is `google/gemma-4-E4B-it`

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
