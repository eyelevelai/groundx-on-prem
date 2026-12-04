## 1. Update the AWS example values comment

- [x] 1.1 Replace the upload-only DLQ line above `stream.topics` in `src/groundx/values/values.aws.services.yaml` with the ingest-queue DLQ (`maxReceiveCount >= 5`), no-DLQ-on-`update`, and queue-server retry delay lines
  check: grep -q "maxReceiveCount >= 5" src/groundx/values/values.aws.services.yaml && grep -q "update queue should have no DLQ" src/groundx/values/values.aws.services.yaml && ! grep -q "Upload DLQs require maxReceiveCount >= 4" src/groundx/values/values.aws.services.yaml
- [x] 1.2 Mirror the identical lines into `helm/values/values.aws.services.yaml`
  check: grep -q "maxReceiveCount >= 5" helm/values/values.aws.services.yaml && grep -q "update queue should have no DLQ" helm/values/values.aws.services.yaml && cmp src/groundx/values/values.aws.services.yaml helm/values/values.aws.services.yaml
- [x] 1.3 Confirm the edit is comment-only in both files (no non-comment line added or removed)
  check: grep -q "maxReceiveCount >= 5" src/groundx/values/values.aws.services.yaml && ! git diff -U0 origin/0.3.0 -- src/groundx/values/values.aws.services.yaml helm/values/values.aws.services.yaml | grep -E '^[+-] ' | grep -vE '^[+-] *#'

See workspace `openspec/changes/<change>/tasks.md` for cross-service coordination and deferred items.
