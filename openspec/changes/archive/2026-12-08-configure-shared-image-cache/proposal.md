## Why

Process and Celery Redis can be separate. Cashbot and Extraction Agents need the same image cache to reuse signed URLs.

## What Changes

Resolve image cache overrides with the existing service cache fields.

## Impact

Only provider image links use the selected connection. Process state, Celery and metrics keep their own connections.
