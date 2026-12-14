## 1. Template slice: worker exits 3 stay stopped, rendered and gated

- [x] 1.1 Set `autorestart=unexpected` and `exitcodes=3` on the worker program in `src/groundx/templates/resources/summary-supervisord-conf.yaml` and copy the file byte for byte to `helm/templates/resources/summary-supervisord-conf.yaml`; leave the monitor and health programs at `autorestart=true`.
  check: for f in src/groundx/templates/resources/summary-supervisord-conf.yaml helm/templates/resources/summary-supervisord-conf.yaml; do awk '/\[program:/{p=0} /summary\.celery_inference\.appSummary worker/{p=1;n++} p&&/autorestart=unexpected/{a++} p&&/exitcodes=3/{e++} END{exit !(n>0&&a==n&&e==n)}' "$f" && awk '/\[program:celery_(monitor|health)\]/{p=1} p&&/autorestart=/{if($0~/autorestart=true/)c++; else bad=1; p=0} END{exit !(c==2&&!bad)}' "$f" || exit 1; done; cmp src/groundx/templates/resources/summary-supervisord-conf.yaml helm/templates/resources/summary-supervisord-conf.yaml
- [x] 1.2 Hand-patch the same two lines on every summary worker program in the nine `summary-inference-supervisord-conf-map` renderings of `src/groundx/tests/__snapshot__/resources_test.yaml.snap`; change no other line and do not run `helm unittest -u`.
  check: awk '/\[program:/{p=0} /summary\.celery_inference\.appSummary worker/{p=1;n++} p&&/autorestart=unexpected/{a++} p&&/exitcodes=3/{e++} END{exit !(n>0&&a==n&&e==n)}' src/groundx/tests/__snapshot__/resources_test.yaml.snap
- [x] 1.3 Run the repo gate (lint, helm-unittest against the patched snapshots, snapshot-stability and mirror checks) with the pinned helm.
  check: awk '/\[program:/{p=0} /summary\.celery_inference\.appSummary worker/{p=1;n++} p&&/exitcodes=3/{e++} END{exit !(n>0&&e==n)}' src/groundx/tests/__snapshot__/resources_test.yaml.snap && bash .build/bin/validate-helm.sh

## 2. Terraform path

- [x] 2.1 Set `autorestart=unexpected` and `exitcodes=3` on the worker program in `terraform/groundx-operator/modules/summary/supervisord.conf.tpl`; monitor and health stay `autorestart=true`.
  check: f=terraform/groundx-operator/modules/summary/supervisord.conf.tpl; awk '/\[program:/{p=0} /summary\.celery_inference\.appSummary worker/{p=1;n++} p&&/autorestart=unexpected/{a++} p&&/exitcodes=3/{e++} END{exit !(n>0&&a==n&&e==n)}' "$f" && awk '/\[program:celery_(monitor|health)\]/{p=1} p&&/autorestart=/{if($0~/autorestart=true/)c++; else bad=1; p=0} END{exit !(c==2&&!bad)}' "$f"

## 3. Upgrade guide

- [x] 3.1 In the Summary GPU sizing section of `docs/upgrades.md`, add the pre-upgrade warning for 24 GB GPU installs at the default `deviceUtilize` 0.48 (set the 24 GB values first; a failed load no longer retries with a larger share) and what an operator sees on a failed load: restart count rises, `CrashLoopBackOff`, liveness 503, `kubectl logs <pod> --previous` with `model load failed; exiting worker`, and that a rolling update can stall behind the pod. Add no heading.
  check: awk '/^## Summary GPU sizing/{f=1;next} /^## /{f=0} f' docs/upgrades.md | grep -Fq 'CrashLoopBackOff' && awk '/^## Summary GPU sizing/{f=1;next} /^## /{f=0} f' docs/upgrades.md | grep -Fq -- '--previous' && awk '/^## Summary GPU sizing/{f=1;next} /^## /{f=0} f' docs/upgrades.md | grep -Fq 'model load failed; exiting worker' && awk '/^## Summary GPU sizing/{f=1;next} /^## /{f=0} f' docs/upgrades.md | grep -Fq '503' && test "$(git diff origin/0.3.0 -U0 -- docs/upgrades.md | grep -c '^+#')" = 0

See workspace `openspec/changes/gx-116-a-summary-model-copy-that-fails-to-load/tasks.md` for cross-service coordination and deferred items.
