## Why

The paired ai-server change makes a summary worker whose model fails to load exit with status 3 instead of retrying at twice its GPU share. The chart currently runs every summary worker with `autorestart=true`, so supervisord would restart that exit in place, the failure would stay inside the pod, and the pod would look healthy to Kubernetes. The chart must treat exit 3 as expected so the program stays stopped, the pod fails its liveness check, and the kubelet restarts the container where an operator can see it.

The default `summary.inference.deviceUtilize` of 0.48 does not fit a 24 GB GPU. Once the larger retry is gone, such an install fails to load at the default until the value is raised, so the upgrade docs must warn about it before upgrade.

Authority: the GX-116 Linear issue body and Ben's comment that removing the retry is fine provided the logs and the pod state show a clear error.

## What Changes

- The worker program in the summary supervisord config (`src/groundx/templates/resources/summary-supervisord-conf.yaml`) sets `autorestart=unexpected` and `exitcodes=3`. The monitor and health programs keep `autorestart=true`.
- `helm/` mirrors the template byte for byte, and `terraform/groundx-operator/modules/summary/supervisord.conf.tpl` gets the same two settings on its worker program.
- The matching lines in `src/groundx/tests/__snapshot__/resources_test.yaml.snap` are hand-patched and checked with the repo's validator. No snapshot is regenerated.
- Summary GPU sizing moves from `docs/upgrades.md` to the values reference, `helm/README.md` (with the same section in its source, `src/groundx/README.md`), linked from the README and `AGENTS.md`; the failed-load log line points straight to that section. The README keeps only the 48 GB default and the link. `CONTRIBUTING.md` now puts operator guides in `helm/README.md` or under `docs/`, and says not to repeat a guide's settings in the README, and that operator error messages point directly to a human-facing guide. The sizing section adds what an operator sees on a failed load: the pod restart count rises, the pod reaches `CrashLoopBackOff`, liveness returns 503, and `kubectl logs --previous` shows the failed-load log. `docs/upgrades.md` keeps its heading as a short pointer with the pre-upgrade warnings for 24 GB GPU installs and for several workers per pod.
- No new values key, template or image change. Not breaking for the chart alone.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `summary-inference-gpu-sizing`: a worker that fails to load its model stays stopped under supervisord and the pod restarts visibly, and the docs warn that the default share does not fit a 24 GB GPU.

## Blast radius and rollout

- **Who redeploys.** Every install with self-hosted summary: the ConfigMap changes, so summary-inference pods are replaced on upgrade.
- **Pairing with the image.** The exit-3 behavior ships in the ai-server image. A new chart with an old image changes nothing, because the old image still exits 1, which `unexpected` restarts in place. A new image with an old chart restarts exit 3 in place and hides the failure. Ship the chart with or before the image, in one release.
- **What the new pod state does.** A failed load leaves the pod failing liveness and restarting, so it can sit unready or in `CrashLoopBackOff`. Rollouts and node drains are unaffected in kind, since the pod is replaced or evicted like any unready pod; the docs say a rolling update can stall behind such a pod.
- **Data.** No database, volume or stored data changes.
- **Rollback.** `helm rollback` restores `autorestart=true`.

Open design questions: none.

## Impact

- Templates and config: `src/groundx/templates/resources/summary-supervisord-conf.yaml`, `helm/templates/resources/summary-supervisord-conf.yaml`, `terraform/groundx-operator/modules/summary/supervisord.conf.tpl`.
- Tests: `src/groundx/tests/__snapshot__/resources_test.yaml.snap`.
- Specs: `openspec/specs/summary-inference-gpu-sizing/spec.md`.
- Docs: `src/groundx/README.md`, `helm/README.md`, `docs/upgrades.md`, `README.md`, `AGENTS.md`, `CONTRIBUTING.md`.
- Consumers: ai-server changes the exit status in its own change. The harness documents the behavior in its own change.
- Out of scope: chart defaults and sizing values (GX-100), the model-load lock (GX-104, GX-114).
