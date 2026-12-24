# celery-queue-autoscaling Specification

## Purpose

Scale Celery workers from total queue depth without multiplying demand by the current number of ready pods.

## Requirements

### Requirement: Celery queue depth per pod
The chart SHALL render an AverageValue target for each external :task metric and retain Value for other external metrics.

#### Scenario: Queue and throughput on the same worker
- **GIVEN** a worker with a configured target of 2
- **WHEN** the autoscaler is rendered
- **THEN** the task target uses averageValue 2 and the throughput target uses value 2
