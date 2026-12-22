# extract-agent-autoscaling Specification

## Purpose

Allow operators to add extraction capacity faster without shortening the scale-down window.

## Requirements

### Requirement: Extraction agent scale-up timing
The extraction agent autoscaler SHALL allow faster scale-up without shortening scale-down.

#### Scenario: Scale up during an extraction backlog
- **GIVEN** an enabled extraction agent autoscaler with upCooldown set to 30 and the default cooldown
- **WHEN** Helm renders the autoscaler
- **THEN** the scale-up stabilization window and both scale-up policy periods are 30 seconds
- **AND** the scale-down window and both scale-down policy periods remain 150 seconds

#### Scenario: Existing configuration
- **GIVEN** no upCooldown override
- **WHEN** Helm renders the autoscaler
- **THEN** scale-up uses cooldown and scale-down uses twice cooldown
