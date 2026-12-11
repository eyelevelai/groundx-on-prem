# openai-example-model Specification

## Purpose
Select the approved OpenAI model in bundled example values while preserving explicit overrides, self-hosted defaults and image transport.

## Requirements

### Requirement: OpenAI examples select the approved image model

Bundled OpenAI examples SHALL select `gpt-6.2-sol` without explicit reasoning effort and SHALL preserve their provider and image transport.

#### Scenario: Extraction uses its separately selected OpenAI provider

- **WHEN** the extraction OpenAI example is rendered
- **THEN** `AgentSettings` contains `model_id="gpt-6.2-sol"` and `service="openai"`
- **AND** it contains no `reasoning_effort` setting
- **AND** explicit user overrides and self-hosted defaults retain existing behavior
