## 1. Chart
- [x] 1.1 Add the values, schema and conditional Go config rendering to both chart copies.
- [x] 1.2 Document requirements for private file servers and signed URLs.
- [x] 1.3 Verify the gateway-disabled case, render both copies, run the upload parser and pass the Helm gate.

## 2. Release
- [x] 2.1 Test the rendered configuration and compatible upload worker with private DNS, signed GETs and redirects on an isolated network.
- [ ] 2.2 The release owner must publish a compatible chart and upload image together. Before each approved cluster upgrade, the operator must confirm private origins and connectivity, stage both allowed and denied downloads, and restore the previous Helm revision if verification fails.

## Verification

Helm 3.19.0 and the pinned helm-unittest 1.1.2 passed the full validation script, including all 552 tests. Both charts rendered the same upload configuration with a private origin and the gateway disabled. The Cashbot worker decoded it and the controlled fixture confirmed denial with an empty list, access with the exact origin, and an independent decision for the redirect destination. No running cluster was changed.

## Isolated on-prem verification

The Linux upload worker consumed three Kafka batches using Helm-rendered settings, private DNS, MySQL and Redis. Each batch included a direct PDF, a simulated signed GET and a redirect to a second private origin. HTTP fixtures served the files and accepted storage writes.

| Private origins listed | Forwarded | Rejected |
| --- | ---: | ---: |
| None | 0 | 3 |
| First origin | 2 | 1 |
| Both origins | 3 | 0 |

No request reached an unlisted destination. The five document IDs forwarded to `file-update` matched the successful MySQL rows. The four rejected rows had no content URL. This test used no published image or live cluster.
