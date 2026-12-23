## ADDED Requirements

### Requirement: Configure EKS CloudWatch resource requests
EKS SHALL apply resource overrides by agent name and omit the resources key when no override is set.

#### Scenario: Verify deployment scope
- **GIVEN** a deployment with two named collectors
- **WHEN** Terraform renders their add-on configuration
- **THEN** each receives only its own settings and deployments without overrides still inherit EKS defaults
