## Goals / Non-Goals

Goal: the AWS example values comment states the shared ingest delivery limit so operators size DLQs correctly. Non-goals: any key, value, default, schema, template, or rendered-manifest change; defining retry counts (the `cashbot-go` GX-139 change owns them).

## Decisions

- **Edit the existing comment block only.** The block above `stream.topics` in `src/groundx/values/values.aws.services.yaml` keeps its first two lines and replaces the upload-only DLQ line with: every ingest queue DLQ needs `maxReceiveCount >= 5`. `helm/values/values.aws.services.yaml` gets the same lines, mirrored by hand because no regen script exists.
- **Why 5.** The `cashbot-go` bound writes the failure on delivery 4, and a failed terminal write needs one more delivery, so a DLQ must not redrive before delivery 5. Redrive happens when the receive count exceeds `maxReceiveCount` (AWS SQS Developer Guide, dead-letter queue redrive policy).
- **Why no DLQ on `update` with large-file delivery.** It applies only to installs using large-file delivery, which is off by default. The values comment and the upgrade note state it in place, so an operator does not have to open another guide. In `cashbot-go`, a `QueueTrainFile` task with a routed document is not ended at the delivery limit; it keeps processing past the limit (`failPastDeliveryBound`), and that processing leaves the message for redelivery while the routed document waits (`QueueFileOutcome`), as it already does on master. Routing recovery ends it: once the routed document is no longer active, the task is ended and the message is acknowledged. A DLQ would move that message out and drop the task.
- **Other files.** `docs/agents/large-file-delivery.md` states the same `maxReceiveCount >= 5` rule for the large-file queue and the `update` queue note. `docs/upgrades.md` gets an upgrade note for operators with an ingest DLQ: 5 or more lets the failed status be written (the old upload-only rule was 4). Nothing else in `src/groundx` or `helm` names the upload-only rule (search for `maxReceiveCount` and `Upload DLQs`).

## Existing mechanisms

Adds no config key, flag, class, helper, constant, table, workflow, or delivery path; it only rewrites an existing comment. The mirror-by-hand step reuses the existing `src/groundx` to `helm` mirror convention; no close existing sync mechanism exists (`openspec/config.yaml` states there is no regen script).

## Risks / Rollout

Comment-only: rendered manifests, config hashes and pod specs are unchanged, so no restarts, including Kafka installs. Released with the normal chart publish; rollback is reverting the commit. The src and helm copies must stay byte-identical for this file (`cmp`).
