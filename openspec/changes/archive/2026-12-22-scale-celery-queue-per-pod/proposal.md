## Why

Every installation with Celery autoscaling can request too many pods. The metrics service reports the total waiting tasks divided by the queue threshold. A Value target multiplies this ratio by the number of ready pods again.

## What Changes

Use AverageValue for external :task metrics in both charts. Keep the configured target, limits, cooldowns and all other metric types.

## Impact

Existing queue workers may scale up less aggressively and drain bursts more slowly. Check queue age and capacity during rollout. Reverting the chart restores the previous scaling calculation. No data or credential changes are required.
