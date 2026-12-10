## ADDED Requirements

### Requirement: Service Celery endpoints
The chart SHALL accept celeryBrokerUrl and celeryResultBackend independently for Layout, Summary, Ranker, Extraction and Workspace. Each omitted setting SHALL retain its existing endpoint. Configuring a Celery endpoint SHALL preserve the image-link and metrics Redis selections.

#### Scenario: Separate queues and results
- **WHEN** a service supplies different Redis URLs for queues and results
- **THEN** its producer and worker use the specified queue and result URLs. Queue-depth metrics for an overridden Redis queue read the broker database.
