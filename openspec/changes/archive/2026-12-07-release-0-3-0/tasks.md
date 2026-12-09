## Release

- [x] Record exact source revisions, prior dev identities and image inventory.
- [x] Build and verify every 0.3.0 chart-default application image through existing Actions.
- [x] Bump both chart metadata files and pass existing chart checks without changing snapshots.
- [x] Withdraw the chart publication, restore the original Helm index and verify the archive, GitHub release and tag are absent; retain application images.

## Production EKS

- [x] Verify fresh live state, immutable image mappings and compatibility with shared-queue consumers; record rollback images.
- [x] Update compatible EKS application images without upgrading Helm or changing live Secrets, sidecars, scaling or the API availability repair.
- [x] Verify ready workloads, actual running digests, runtime guard and unchanged configuration; record production service exclusions.
- [x] Update summary-1/2/3 one idle worker at a time to the tested Cashbot binary and verify source, local health and unchanged configuration.
- [x] Deploy the matching PreProcessTrainFile image with schema admission, unchanged configuration and event-source mappings; verify protected ADP mode/lifetime handoffs and successful callback.
- [x] Apply the existing `remote_url` transport setting and verify a normal protected production extraction. The unchanged 12-field case passed exactly, actual Python review selected `remote_url`, and its deployed cache returned an unchanged complete URL and expiry twice without signing or writes.
- [x] Configure the shared image-link cache separately from Celery. Verify the existing queues against the reported metrics.
- [x] Check production request transport in both services. Verify both cache clients resolve the same complete URL and expiry for all 95 observed records.
- [x] Score all five registered production fixtures against the original inputs and targets. ADP matched 101/102 fields, Arcadia 90/94, Warner Armstrong 543/554, Energy 94/94 and Generic 94/94. All five passed their structure checks.
- [x] Verify all 12 saved fields for both public and protected defaults. Confirm ordinary RAG search returns the uploaded document and expected text.
- [x] Check runtime health and the test window in CloudWatch. The queue peaked at 17 then drained. Both API replicas stayed ready. Production RDS connections ranged from 6 to 34 on the writer instance and 6 to 21 on the reader instance.
- [x] Record the Arcadia difference. It saved the $3.24 account surcharge instead of four $0.81 meter surcharges. The run did not establish a release regression.
- [x] Verify the nonproduction ADP gateway independently. After S3 returned 404 for the deleted test image, a second request with the same URL correctly read a different code. The registered production ADP fixture used OpenAI.
- [x] Remove test buckets, workflows and keys. Verify six worker staging directories are absent, both prior binaries are preserved on each host, and all 34 test storage prefixes are empty. Retain the rollback files and closeout receipt.

## Dev acceptance

Dev testing was paused to prioritize production. The remaining dev cases and dev-wide acceptance are deferred. Production results above cover the hosted rollout.
