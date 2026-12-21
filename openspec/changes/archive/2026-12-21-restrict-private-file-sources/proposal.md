# Configure private file sources

## Why

On-prem installations that fetch from internal services must list those origins before upgrading the upload worker. Other deployments can retain an empty list. No cluster or stateful resource changes occur until an operator upgrades.

## What Changes

Expose `fileAccess.allowedPrivateSourceOrigins` in both chart copies and render it independently of the file gateway. Preserve empty defaults. Upgrade the chart and compatible upload image together. Restore the previous Helm revision on failure.

## Capabilities

### Modified Capabilities

- `local-file-gateway` carries the worker's independent source policy.

## Impact

Only the Go configuration changes. Existing private source URLs need operator action. No hosted deployment, public API, storage migration or new secret is required.

## Open Questions

None.
