## ADDED Requirements

### Requirement: Image cache connection selection

Helm SHALL select the first endpoint with an address from the service image cache and cache.imageLinks, including that endpoint’s topology, TLS and credentials. Without an override, services SHALL use the main cache. Render the selected connection into the Go and Python configurations.

#### Scenario: Shared image cache

- **WHEN** extract overrides a shared image cache and summary has no override
- **THEN** extract uses its own complete connection and summary uses the shared connection
