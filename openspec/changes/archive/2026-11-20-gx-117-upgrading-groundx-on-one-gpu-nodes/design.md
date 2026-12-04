## Goals / Non-Goals

**Goals**

- Tell an operator with one GPU per layout or ranker pod, and no spare GPU, why an upgrade stalls and what to set. Scope and blast radius: `proposal.md`.

**Non-Goals**

- No chart default. The chart does not choose a rollout strategy; the operator does (Benjamin Fletcher, GX-117, 2026-12-03).
- No template, value, schema, test, snapshot or `helm/` mirror change. The `<svc>.inference.updateStrategy` string already exists for layout, ranker and summary and renders `strategy.type` when it is set.
- No `maxSurge` or `maxUnavailable` advice for the inference services: the chart has no values key for them there.

## Decisions

### D1. One section before "Summary GPU sizing"

The section goes in `docs/upgrades.md` before "Summary GPU sizing", which already tells a summary operator to set `Recreate`. The new section links to it for summary. `AGENTS.md` places detailed upgrade procedures in dedicated guides, so `README.md` is not touched.

### D2. The operator chooses

The section gives the two cases (one pod and no spare GPU: `Recreate`; spare capacity: the default) and leaves the choice to the operator, with the cost of each stated.

### D3. Harness guidance

The matching `groundx-studio-harness` references change in a separate PR in that repository, as the on-prem repository guide requires when deployment guidance changes.
