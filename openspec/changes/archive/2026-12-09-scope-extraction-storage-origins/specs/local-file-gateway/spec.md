## ADDED Requirements

### Requirement: Extraction-store trusted origins

The chart SHALL accept `extract.file.trustedOrigins` with the same HTTPS origin restrictions as `fileAccess.trustedOrigins` and render those origins only in the extraction SDK's `url_aliases`. Extraction SHALL inherit primary origins only for the same store.

#### Scenario: Separate extraction bucket

- **WHEN** primary and extraction stores use different buckets and each declares historical origins
- **THEN** extraction includes its own historical origins and excludes the primary origins
- **AND** primary-store consumers do not receive the extraction origins.
