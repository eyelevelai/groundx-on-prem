# Update OpenAI example model

## Why

The OpenAI examples select an older model, and the extraction example falls back to the SDK model.

## What Changes

Update bundled OpenAI examples to `gpt-6.2-sol` with no explicit reasoning effort. Extraction explicitly selects this model where it already selects its own provider.

Only installs using these example values change at their next Helm upgrade. Model latency, cost and answers can change. No storage, matching, QA, validation or save algorithm changes. Existing user values and the self-hosted default remain unchanged. Revert these values and reapply the chart to roll back.

Open design questions: none.
