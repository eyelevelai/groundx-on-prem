# Design

Target the `0.3.0` release branch and retain its chart, templates, tests and CI. Carry only the OpenAI example model changes and their rendered expectations.

Edit the four existing OpenAI example values files and their published mirrors. Keep existing service names and image delivery. In the extraction example, retain its separate OpenAI service and explicitly set `modelId`; otherwise the SDK chooses its own model. Remove the examples' explicit reasoning effort.

Use the existing extraction-example snapshots to assert its model, original service and absence of a reasoning setting. Add no test cases or CI jobs. Preserve all existing override and self-hosted tests. Patch only affected snapshot values and config hashes. Run the full Helm gate. Live Generic QA checks run locally, outside CI, and do not establish complete extraction acceptance. No deployment is included.
