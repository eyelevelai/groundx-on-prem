## REMOVED Requirements

### Requirement: An unset version key leaves the module input `null`, reproducing today's behavior
**Reason**: Terraform owns the default version for a fresh installation.
**Migration**: Existing direct Terraform users on another version must pin the running version before planning.

### Requirement: `setup-eks` emits the declared default version for a not-yet-created cluster
**Reason**: Terraform owns the default version for a fresh installation.
**Migration**: Existing direct Terraform users on another version must pin the running version before planning.

### Requirement: Documentation states AWS's version-selection behavior as "the AWS default version"
**Reason**: Terraform owns the default version for a fresh installation.
**Migration**: Existing direct Terraform users on another version must pin the running version before planning.

## ADDED Requirements

### Requirement: Terraform selects the basic installation version
Terraform SHALL default the EKS module version to 1.35 when the environment version is omitted or null. An explicit version SHALL take precedence. Fresh setup runs SHALL rely on the Terraform default.

#### Scenario: New search or ingest installation
- **WHEN** setup finds no EKS cluster in readable state
- **THEN** the generated environment has no version override and Terraform requests 1.35.

#### Scenario: Existing installation uses Terraform directly
- **WHEN** the operator pins the running version in the environment
- **THEN** Terraform targets the pinned version.

## MODIFIED Requirements

### Requirement: Tests guard only the logic whose regression would harm a live cluster
The existing Terraform test SHALL verify the default EKS version. The installer tests SHALL cover fresh state, an existing cluster, the selected region and unreadable state or version.

#### Scenario: Lookup fails for an existing cluster
- **WHEN** setup cannot read state or the existing cluster version
- **THEN** it stops before generating replacement inputs.
