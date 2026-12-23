## Why

The API Deployment template honors an explicit pod shutdown grace period for all five services, but the schema rejects it on layout, ranker and summary.

## What Changes

Validate the same optional nonnegative integer on every API. Keep the existing timeout plus 30 seconds when omitted. Reject negative overrides, including on extract and workspace.

## Capabilities

### Modified Capabilities
- `api-graceful-shutdown`: allow the same pod grace override on every API.

## Impact

Existing defaults, worker settings and Gunicorn timeouts remain unchanged. A short override may end a request before Gunicorn finishes draining. Remove new overrides before returning to a chart that rejects them.
