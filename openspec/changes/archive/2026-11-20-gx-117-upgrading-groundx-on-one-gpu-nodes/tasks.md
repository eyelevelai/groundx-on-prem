## 1. The GPU inference upgrades section

- [x] 1.1 Add a "GPU inference upgrades" section before "Summary GPU sizing" in `docs/upgrades.md` stating that the chart sets no update strategy by default, so a changed inference pod is replaced by starting the new pod first.
  check: bash -c 's=$(sed -n "/^## GPU inference upgrades/,/^## Summary GPU sizing/p" docs/upgrades.md); grep -q "sets no update strategy by default" <<<"$s"'
- [x] 1.2 State what stalls: a new layout or ranker pod `Pending` on `Insufficient nvidia.com/gpu` with one GPU per pod and no spare GPU, and a summary pod that can start beside the old ones and fail to load its model.
  check: bash -c 's=$(sed -n "/^## GPU inference upgrades/,/^## Summary GPU sizing/p" docs/upgrades.md); grep -q "Insufficient nvidia.com/gpu" <<<"$s" && grep -q "fail to load its model" <<<"$s"'
- [x] 1.3 Tell the operator to choose the strategy per service: `updateStrategy: Recreate` for one pod and no spare GPU (example `layout.inference.updateStrategy`), with the downtime until the new pod has loaded its model, and the default when there is spare capacity.
  check: bash -c 's=$(sed -n "/^## GPU inference upgrades/,/^## Summary GPU sizing/p" docs/upgrades.md); grep -qE "updateStrategy.{1,4}to.{1,4}Recreate" <<<"$s" && grep -q "layout.inference.updateStrategy" <<<"$s" && grep -q "spare GPU" <<<"$s"'
- [x] 1.4 Name `kubectl rollout status` as the completion check.
  check: bash -c 's=$(sed -n "/^## GPU inference upgrades/,/^## Summary GPU sizing/p" docs/upgrades.md); grep -q "kubectl rollout status" <<<"$s"'
- [x] 1.5 The section does not say the chart renders `maxSurge`, `maxUnavailable` or a strategy by itself.
  check: bash -c 's=$(sed -n "/^## GPU inference upgrades/,/^## Summary GPU sizing/p" docs/upgrades.md); ! grep -qi "maxSurge\|maxUnavailable" <<<"$s"'

## 2. Scope and gate

- [x] 2.1 The change touches documentation and `openspec/` only: nothing under `src/`, `helm/`, `.build/` or `helm-releases/` differs from the merge base with `origin/0.3.0`.
  check: bash -c 'b=$(git merge-base HEAD origin/0.3.0) && [ -z "$(git diff --name-only "$b" -- src helm .build helm-releases)" ]'
- [x] 2.2 The repo's pre-push gate (`.build/bin/validate-helm.sh`) passes on the branch, run by the pre-push hook.
  check: n/a — the gate executes a repo script in a privileged repo; the pre-push hook owns it and the pipeline does not run it as an acceptance check

## 3. Merge order

- [x] 3.1 Before review, merge the latest `origin/0.3.0` into the branch; open PRs that edit `docs/upgrades.md` on the same base touch nearby paragraphs.
  check: n/a — a review-time merge step, not a behavior of the change

See workspace `openspec/changes/gx-117-upgrading-groundx-on-one-gpu-nodes/tasks.md` for cross-service coordination and deferred items.
