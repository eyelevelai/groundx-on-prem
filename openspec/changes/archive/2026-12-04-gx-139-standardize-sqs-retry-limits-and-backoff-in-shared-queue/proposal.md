## Why

The shared retry policy in `cashbot-go` (GX-139) bounds every ingest consumer, not only upload. The AWS example values comment still describes only the upload, process and summary hold and a DLQ rule for the upload queue. Operators sizing queues and dead-letter settings from it would set values that no longer match the policy.

## What Changes

Update the comment above `stream.topics` in `values.aws.services.yaml` so it states: every ingest-queue DLQ needs a `maxReceiveCount` of at least 5. The 10+ minute visibility requirement stays. The comment, `docs/upgrades.md` and `docs/agents/large-file-delivery.md` add that, with large-file delivery in use, the `update` queue (`QueueTrainFile`) should have no DLQ. `docs/upgrades.md` tells operators with an ingest DLQ to set `maxReceiveCount` to 5 or more so the failed status is written; a DLQ at 4 or less loses nothing compared with today.

The edit is comment-only. No key, value, default, or rendered manifest changes. The text is identical in `src/groundx/values/values.aws.services.yaml` and its hand-maintained mirror `helm/values/values.aws.services.yaml`. The `values-contract-semantics` spec requirement for this comment is updated to match.

This affects self-hosted AWS operators who read the example or the upgrade notes. Existing installations, including Kafka installs, render identically and restart nothing. Release with the normal chart publish, with rollback by reverting this change. Retry values and counting rules are defined in the `cashbot-go` change, not here.

## Capabilities

Modify `values-contract-semantics` to update the AWS example values requirement on the SQS queue hold and DLQ guidance.
