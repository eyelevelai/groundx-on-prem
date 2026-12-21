# Render the upload policy

Use the existing fileAccess values, schema, config helper and Go config Secret. The Cashbot change `restrict-private-file-sources` owns validation and connection enforcement. Nonempty lists must render even when the gateway is disabled. Keep storage aliases independent and omit the field when empty to preserve existing manifests.

Stage the paired chart and upload image with the operator's private origins first. Verify public, private and signed reads, denial of unlisted origins, and worker readiness before a rolling upgrade. Restart upload workers when changing configuration alone. No persistent data change. Roll back the Helm release and verify the previous image and configuration if checks fail.
