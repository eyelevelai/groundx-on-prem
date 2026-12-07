- [x] Verify current values, helper, generated Python and worker provider-format selection.
- [x] Add a default-link assertion to the existing extract render case and observe it fail on the old default.
- [x] Change and mirror the existing default and helper fallback; preserve explicit overrides.
- [x] Update affected default snapshots only and pass the full Helm gate and strict OpenSpec validation.
- [x] Verify a compatible worker and live link delivery before deployment acceptance; keep duplicate-record diagnosis independent.

AWS dev uses worker `69a71d0`, SDK 4.2.1 and this chart's relevant `remote_url` configuration on ECS. All five registered workflows meet unchanged targets, public/protected defaults and RAG checks pass, and native S3 downloads/reuse pass. This is not a Helm installation. On-prem deployment and storage/provider qualification is [GX-197, assigned to Guru Varshini](https://linear.app/valantor/issue/GX-197/verify-on-prem-extraction-rag-and-native-image-delivery); no on-prem acceptance is claimed.
