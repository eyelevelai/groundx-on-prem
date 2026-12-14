## Why

Historical extraction file URLs can name a different bucket from the primary file store. The operator needs to preserve those URLs on upgrade without treating them as aliases of the primary bucket.

## What Changes

Accept `extract.file.trustedOrigins` using the same validation, URL construction and extraction SDK field as primary-store aliases.

## Capabilities

### Modified Capabilities

- `local-file-gateway`: Configure historical extraction-store origins independently of gateway activation.

## Impact

GroundX chart, published chart mirror, extraction settings and deployment reference. No SDK or gateway changes.
