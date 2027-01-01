# Contributing

## Pull Requests

- Open PRs as drafts. A human marks them ready for review.
- A ready PR and each update run Helm and both live Strimzi checks. Wait for
  `On-Prem PR checks` on the latest revision before merging. Branch pushes
  still run the independent Helm check.

- Keep Helm chart changes in `src/groundx/` first; mirror to `helm/` when the
  change needs to ship through the published chart.
- Explain chart behavior in committed comments only when it captures a
  non-obvious invariant, operational risk, or template constraint.
- Put ticket discussion, rejected approaches, and implementation history in
  Linear, OpenSpec, or the PR body.
- Call out any `src/groundx/` to `helm/` mirror work in the PR.

## Validation

Read the source template, its values and helpers, rendered consumers, and
existing chart tests before changing it. Reuse the current chart pattern and
make the smallest change that preserves dependent installs. Extend an existing
Helm test or render check when it can prove the consequential deployment
behavior; add a new case only when the existing coverage cannot. Keep required
render, snapshot, and approval checks. Reuse the owning suite, fixtures and CI
job before adding another checker or workflow. Weigh how common the affected
configuration is and the impact of a failed install or upgrade against extra
fixture maintenance and CI runtime. A rendered resource can prove a values
change. Keep lifecycle checks for effects that only appear during deployment.

- Run `.build/bin/validate-helm.sh` for chart logic or snapshot changes. It creates
  the temporary OCR test credentials and verifies the pinned test plugin.
- Run `helm template` or an existing focused render command for values/template
  changes.
- For docs-only changes, run `git diff --check` before pushing.
