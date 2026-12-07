## Why

Extraction Agents defaults to embedded images even when its model provider supports links. The deployment default must select the existing native image-link path.

## What Changes

- Default `extract.agent.imageTransport` and its helper fallback to `remote_url` in source and published charts.
- Preserve explicit inline configuration and provider-required Base64/Bedrock formats in the compatible worker.
- Extend existing render assertions and update only snapshots affected by the new default. No CI job or live test is added.

## Capabilities

### New Capabilities

- `extract-agent-image-transport`: default link delivery with explicit operator overrides.

### Modified Capabilities

None.

## Impact

Requires the compatible Extraction Agents image from PR #247. Configured native endpoints, authorization, link lifetime and existing storage fallback remain unchanged. This change does not establish a fix for duplicate extraction records and does not deploy an existing installation.
