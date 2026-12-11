## Goals / Non-Goals

Goal: the AWS example values comment states the shared ingest delivery limit so operators size DLQs correctly. Non-goals: any key, value, default, schema, template, or rendered-manifest change; defining retry counts (the `cashbot-go` GX-139 change owns them).

## Decisions

- **Edit the existing comment block only.** The block above `stream.topics` in `src/groundx/values/values.aws.services.yaml` keeps its first two lines and replaces the upload-only DLQ line with: every ingest queue DLQ needs `maxReceiveCount >= 5`. `helm/values/values.aws.services.yaml` gets the same lines, mirrored by hand because no regen script exists.
- **Why 5.** The `cashbot-go` bound writes the failure on delivery 4, and a failed terminal write needs one more delivery, so a DLQ must not redrive before delivery 5. Redrive happens when the receive count exceeds `maxReceiveCount` (contract.md, dlq-redrive-threshold, cited AWS SQS Developer Guide).
- **Why no DLQ on `update`, and only in the large-file doc.** It applies only to installs using large-file delivery, which is off by default, so it lives in `docs/agents/large-file-delivery.md`, not the general values comment. In `cashbot-go`, a `QueueTrainFile` task with a routed document is not ended at the delivery limit; it keeps processing past the limit, and routing recovery finishes the task (`pkg/processor/queue.go`, `failPastDeliveryBound`). A DLQ would move that message out and drop the task.
- **Other files.** `docs/agents/large-file-delivery.md` states the same `maxReceiveCount >= 5` rule for the large-file queue and the `update` queue note. `docs/upgrades.md` gets an upgrade note for operators whose ingest DLQ is at 4 or less (the old upload-only rule). Nothing else in `src/groundx` or `helm` names the upload-only rule (search for `maxReceiveCount` and `Upload DLQs`).
- Producer contract shapes confirmed — see `contract.md` for the full cross-service touchpoint.

## Existing mechanisms

Adds no config key, flag, class, helper, constant, table, workflow, or delivery path; it only rewrites an existing comment. The mirror-by-hand step reuses the existing `src/groundx` to `helm` mirror convention; no close existing sync mechanism exists (`openspec/config.yaml` states there is no regen script).

## Risks / Rollout

Comment-only: rendered manifests, config hashes and pod specs are unchanged, so no restarts, including Kafka installs. Released with the normal chart publish; rollback is reverting the commit. The src and helm copies must stay byte-identical for this file (`cmp`).
