## Why

Only Workspace exposed independent queue and result URLs.

## What Changes

Share its Helm names across all five Celery services.

## Impact

Existing queue and result URLs keep their precedence when the new settings are omitted.
