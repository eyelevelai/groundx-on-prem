## Why

One cooldown controls both adding and removing workers. Responding faster to a backlog currently shortens the time workers can stay available as a queue drains.

## What Changes

Support an optional extract.agent.replicas.upCooldown using the existing ranker pattern. Keep both current defaults when omitted.

## Capabilities

### New Capabilities
- `extract-agent-autoscaling`: Independent scale-up timing for the extraction agent.

## Impact

Faster scale-up can use more CPU nodes during bursts. No changes to worker concurrency, task handling or placement.
