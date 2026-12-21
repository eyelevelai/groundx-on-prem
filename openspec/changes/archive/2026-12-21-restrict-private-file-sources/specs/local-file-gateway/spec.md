## ADDED Requirements

### Requirement: Private source origins independent of the gateway

Both chart copies SHALL accept a list of exact HTTP(S) origins at `fileAccess.allowedPrivateSourceOrigins` and render a nonempty list in the Go configuration independently of storage aliases and gateway activation.

#### Scenario: Internal file service without a gateway
- **GIVEN** upload enabled, gateway disabled and no storage aliases
- **WHEN** Helm renders an internal file origin with an explicit port
- **THEN** the upload worker receives the origin including its port and the gateway stays disabled.

#### Scenario: Existing deployment
- **GIVEN** no private sources configured
- **WHEN** Helm renders the chart
- **THEN** existing manifests remain unchanged and the compatible worker allows public sources only.
