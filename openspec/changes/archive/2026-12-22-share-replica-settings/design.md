## Decision

Use one closed replicas object. Keep the positive shutdown minimum for workers that require it with a single additional constraint. Preserve zero for APIs and the extract and workspace workers. Let the chart supply desired when omitted, including on upgrades with stored values.

## Verification

Render all HPA targets with independent overrides and with autoscaling disabled. Verify the metrics configuration, pod deadlines, fixed counts and HPA policies. Compare the hosted upgrade with identical values against the installed release, including hooks.
