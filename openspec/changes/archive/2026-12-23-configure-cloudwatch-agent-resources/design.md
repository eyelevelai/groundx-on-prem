## EKS add-on configuration

Merge the named resources into the existing agent list before encoding the add-on settings. This preserves the version, Container Insights and the optional DNS collector. Each override specifies both requests and limits because the add-on supplies defaults for the entire resources object.

## Rollout

Verify the default and two-collector configurations with mock plans. Inspect the target environment plan for a single in-place add-on update. Check agent readiness and recent metrics. Restore the previous map and reapply if either fails.
