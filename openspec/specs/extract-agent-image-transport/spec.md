# extract-agent-image-transport Specification

## Purpose
Default extraction images to links while retaining explicit transport overrides and the compatible worker's required provider formats.

## Requirements

### Requirement: Extraction image links are the deployment default

The chart SHALL configure `remote_url` when no extraction image transport is supplied. Explicit `pil`, `data_url` and `remote_url` settings SHALL remain supported, with mandatory provider formats enforced by the compatible worker.

#### Scenario: Default extraction configuration

- **WHEN** extraction is enabled without an image transport override
- **THEN** generated Python and workload environment select `remote_url`
- **AND** source and published charts agree

#### Scenario: Explicit operator image transport

- **WHEN** an operator supplies a supported image transport
- **THEN** the generated setting retains that value
- **AND** Bedrock and Base64-only provider requirements remain the worker's responsibility
