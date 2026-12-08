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

### Requirement: Image cache connection selection

Helm SHALL select the first endpoint with an address from the service’s `cache` block and `cache.imageLinks.existing`, with the topology, TLS and credentials of the selected cache. Without an override, services SHALL use the main cache. Render the selected connection into the Go and Python configurations.

#### Scenario: Shared image cache

- **WHEN** extract overrides a shared image cache and summary has no override
- **THEN** extract uses its own complete connection and summary uses the shared connection
