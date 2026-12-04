## Goals / Non-Goals

Goal: the AWS example values comment states the shared ingest retry policy so operators size queues and DLQs correctly. Non-goals: any key, value, default, schema, template, or rendered-manifest change; defining retry counts or delays (the `cashbot-go` GX-139 change owns them).

## Decisions

- **Edit the existing comment block only.** The block above `stream.topics` in `src/groundx/values/values.aws.services.yaml` keeps its first two lines and replaces the upload-only DLQ line with: every ingest queue DLQ needs `maxReceiveCount >= 5`; the `update` queue should have no DLQ; and the queue-server retry delay. `helm/values/values.aws.services.yaml` gets the same lines, mirrored by hand because no regen script exists.
- **Why 5.** The `cashbot-go` bound writes the failure on delivery 4, and a failed terminal write needs one more delivery, so a DLQ must not redrive before delivery 5. Redrive happens when the receive count exceeds `maxReceiveCount` (contract.md, dlq-redrive-threshold, cited AWS SQS Developer Guide).
- **Why no DLQ on `update`.** `QueueTrainFile` messages for routed documents are left unbounded by the `cashbot-go` design; a DLQ would redrive them. Source: workspace `design.md` / brainstorm.md for GX-139 (planning decision, not a resolved code ref).
- **Delay wording.** States 5 minutes growing to a 15 minute cap per message (workspace `design.md` decision 2026-12-04, planning-time value). The ±20% jitter and exact base are left out of the comment; the operator needs the order of magnitude, not the formula. If the `cashbot-go` change finalizes different values, this comment follows them before merge.
- **No other file.** Nothing else in `src/groundx` or `helm` names the upload-only rule (search for `maxReceiveCount` and `Upload DLQs`), so no other text changes.
- Producer contract shapes confirmed — see `contract.md` for the full cross-service touchpoint.

## Existing mechanisms

Adds no config key, flag, class, helper, constant, table, workflow, or delivery path; it only rewrites an existing comment. The mirror-by-hand step reuses the existing `src/groundx` to `helm` mirror convention; no close existing sync mechanism exists (`openspec/config.yaml` states there is no regen script).

## Risks / Rollout

Comment-only: rendered manifests, config hashes and pod specs are unchanged, so no restarts, including Kafka installs. Released with the normal chart publish; rollback is reverting the commit. The src and helm copies must stay byte-identical for this file (`cmp`).
