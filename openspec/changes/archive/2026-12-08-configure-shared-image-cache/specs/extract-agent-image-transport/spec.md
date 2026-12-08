## ADDED Requirements

### Requirement: Image cache connection selection

Helm SHALL select the first endpoint with an address from the service’s `cache` block and `cache.imageLinks.existing`, with the topology, TLS and credentials of the selected cache. Without an override, services SHALL use the main cache. Render the selected connection into the Go and Python configurations.

#### Scenario: Shared image cache

- **WHEN** extract overrides a shared image cache and summary has no override
- **THEN** extract uses its own complete connection and summary uses the shared connection
