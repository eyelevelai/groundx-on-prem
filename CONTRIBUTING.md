# Contributing

## Pull Requests

- Open PRs as drafts. A human marks them ready for review.
- A ready PR and each update run Helm regression checks. Wait for
  `On-Prem PR checks` on the latest revision before merging. Pushes to `main`
  and version branches such as `0.3.0` also run Helm. Feature-branch pushes
  do not start a second run; draft PRs stop before test setup.
- A new PR update cancels the previous run for that PR. A new push to `main`
  or a version branch cancels the previous push run for that branch.
  Release and manual runs are independent and are not canceled by newer runs.
- Both live Strimzi installation and migration checks run on
  release events and manual workflow dispatch, outside the PR gate.

- Follow the [customer documentation rules](docs/agents/repository-guide.md#customer-facing-documentation)
  for the README and customer guides. Keep optional features and detailed
  operating procedures in linked guides. Before moving or adding
  documentation, including for a review comment, reread these rules and check
  the whole PR against them.
- Keep Helm chart changes in `src/groundx/` first; mirror to `helm/` when the
  change needs to ship through the published chart.
- Explain chart behavior in committed comments only when it captures a
  non-obvious invariant, operational risk, or template constraint.
- Put ticket discussion, rejected approaches, and implementation history in
  Linear, OpenSpec, or the PR body.
- Call out any `src/groundx/` to `helm/` mirror work in the PR.

## Operator documentation

Write the README and default `values.yaml` for someone evaluating GroundX or
installing the standard configuration. Put advanced options in the chart
schema and document them in the customer guide that covers them:
`helm/README.md` for chart values, or a topic guide under `docs/`. Link to the
guide once from the relevant section of the main `README.md`, and keep its
settings out of that file. `docs/agents/` is for agent and contributor
guidance; customer guides already there stay until they are moved. An error
message for operators names the guide section that has the fix, not the main
`README.md` or a file in `docs/agents/`.

When a service owns a default, omit the override from generated configuration
unless the operator sets it. Apply chart-owned defaults in the template.

## Validation

Read the source template, its values and helpers, rendered consumers, and
existing chart tests before changing it. Reuse the current chart pattern and
make the smallest change that preserves dependent installs. Extend an existing
Helm test or render check when it can prove the consequential deployment
behavior; add a new case only when the existing coverage cannot. Keep required
render, snapshot, and approval checks.

- Run `.build/bin/validate-helm.sh` for chart logic or snapshot changes. It creates
  the temporary OCR test credentials and verifies the pinned test plugin.
- Run `helm template` or an existing focused render command for values/template
  changes.
- For docs-only changes, run `git diff --check` before pushing.

## Workspace validation

Run the local Helm production gate before changing chart helpers, values, schemas, or snapshots:

```bash
.build/bin/validate-helm.sh
```

The Helm CI gate uses the same script. It lints both chart surfaces, runs Helm unittest, verifies that snapshots did not silently drop empty renders, runs `.build/bin/verify-workspace-chart.py` to prove the workspace API service and metrics contracts stay aligned, and runs `.build/bin/verify-storage-contract.py` to prove StorageClass defaults, provider examples, PVC access modes, mirrored chart files, and the `setup-eks` generated EFS/EBS values and printed Helm commands all render.
