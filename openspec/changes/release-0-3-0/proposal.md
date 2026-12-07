# Publish GroundX 0.3.0

Publish the merged native-image delivery and extraction save fixes as matching application images and a Helm chart. Publishing changes no running customer deployment. Live verification targets the existing dev environment; production and on-prem qualification are excluded.

Build through each owning repository's existing GitHub Actions workflow. Preserve application code, prompts, fixtures, scoring and database configuration. Verify every chart-default image before publishing the chart. Rollback restores the recorded dev binaries, container digests and task definitions without changing data or policies.

Open design questions: none.
