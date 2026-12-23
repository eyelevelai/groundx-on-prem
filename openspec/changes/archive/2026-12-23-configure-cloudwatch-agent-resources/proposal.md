## Why

The EKS add-on uses the same CPU request for every CloudWatch agent. Operators need to size the node agent and the DNS metrics collector independently.

## What Changes

Allow optional resource requests and limits by collector name in the existing EKS Terraform configuration. Omitted collectors retain the add-on defaults.

## Capabilities

### Modified Capabilities

- `eks-cost-controls`

## Impact

Applying an override rolls the corresponding monitoring pods. It can briefly interrupt metrics. Existing installations without overrides have no configuration change. No data migration or application rollout is required. Restore the previous map and reapply to roll back.

Open design questions are resolved.
