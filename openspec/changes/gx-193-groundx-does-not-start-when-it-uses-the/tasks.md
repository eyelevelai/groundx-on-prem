## 1. Seed values run Percona in MASTER, and the gate enforces it

- [x] 1.1 Add `.build/bin/verify-percona-seed-values.py` (standard library plus `yq`, design D4). It exposes `SEED_FILES` (the two relative seed paths, resolved against the repo root when `main` gets no arguments), `SeedCheckError`, `check_seed(path, yq="yq")`, which raises `SeedCheckError` naming the file and the reason, and `main(argv)`, which returns 1 if any file fails and 0 otherwise. Make the stubs in `.build/tests/test_verify_percona_seed_values.py` pass without weakening them.
  check: python3 .build/tests/test_verify_percona_seed_values.py
- [x] 1.2 Add `pxc.configuration` (`[mysqld]` then `pxc_strict_mode=MASTER`) as the first key under `pxc:` in `src/groundx/values/percona/values.cluster.yaml`, and copy the file byte-for-byte to `helm/values/percona/values.cluster.yaml`. Change nothing else in either file.
  check: set -o pipefail; python3 .build/bin/verify-percona-seed-values.py && cmp src/groundx/values/percona/values.cluster.yaml helm/values/percona/values.cluster.yaml && b=$(git merge-base HEAD origin/0.3.0) && for f in src/groundx/values/percona/values.cluster.yaml helm/values/percona/values.cluster.yaml; do a=$(yq -o=json 'del(.pxc.configuration)' "$f" | jq -S .) && m=$(git show "$b:$f" | yq -p=yaml -o=json '.' | jq -S .) && [ -n "$a" ] && [ "$a" != "null" ] && [ "$a" = "$m" ] || { echo "$f differs from $b beyond pxc.configuration" >&2; exit 1; }; done
- [x] 1.3 Add `"values/percona/values.cluster.yaml"` to `MIRRORED_FILES` in `.build/bin/verify-storage-contract.py`, so `verify_mirrors()` fails when the two copies differ.
  check: python3 .build/tests/test_verify_storage_contract.py && python3 -c "import importlib.util; spec=importlib.util.spec_from_file_location('vsc','.build/bin/verify-storage-contract.py'); m=importlib.util.module_from_spec(spec); spec.loader.exec_module(m); assert any('values/percona/values.cluster.yaml' in s for s in m.verify_mirrors())"
- [x] 1.4 Wire both into `.build/bin/validate-helm.sh`. Add `"${PY}" .build/tests/test_verify_percona_seed_values.py` to the "Running guard-script unit tests" block. Add a step `echo "==> Verifying the Percona seed values run strict mode MASTER"` followed by `"${PY}" .build/bin/verify-percona-seed-values.py`, after the OpenSearch seed check. Add one line for it to the `usage()` list.
  check: set -o pipefail; f=.build/bin/validate-helm.sh; grep -qxF '"${PY}" .build/tests/test_verify_percona_seed_values.py' "$f" && grep -qxF '"${PY}" .build/bin/verify-percona-seed-values.py' "$f" && grep -qF 'Percona seed values' "$f" && bash -n "$f"
- [x] 1.5 Run the full chart gate (`bash .build/bin/validate-helm.sh` with `helm` v3.19.0 and `python3` first on a temporary `PATH`) in the verify phase.
  check: n/a — the gate executes a repo script in a privileged repo; the pre-push hook and CI run it, and the pipeline does not run it as an acceptance check

## 2. Database upgrade guide

- [x] 2.1 Add `## Bundled Percona: switch strict mode to MASTER before upgrading` to `docs/agents/database-upgrades.md`, before `## Failure and rollback`, with the procedure in design D3 and every fact in the `database-upgrade-gate` delta. Cite the two Percona pages. Show no `helm upgrade` that passes the seed file with `-f`, and print no password or full values. Follow the customer-documentation rules in `docs/agents/repository-guide.md`.
  check: set -o pipefail; s=$(sed -n '/^## Bundled Percona: switch strict mode to MASTER before upgrading$/,/^## /p' docs/agents/database-upgrades.md); [ -n "$s" ] || { echo "Percona section missing" >&2; exit 1; }; for n in 'pxc_strict_mode=MASTER' '--reuse-values' '--version' 'helm list' 'SELECT @@pxc_strict_mode' '-pxc' 'pxc.size: 1' 'docs.percona.com/percona-xtradb-cluster/8.4/strict-mode.html' 'docs.percona.com/percona-operator-for-mysql/pxc/options.html'; do grep -qF -- "$n" <<<"$s" || { echo "Percona section lacks: $n" >&2; exit 1; }; done; if grep -qE -- '-f[[:space:]]+[^[:space:]]*values\.cluster\.yaml' <<<"$s"; then echo "Percona section passes the seed file with -f" >&2; exit 1; fi
- [x] 2.2 Rewrite the index paragraphs (`docs/agents/database-upgrades.md:36-50`) per design D5. On MySQL, including managed MySQL, the hook keeps `ALGORITHM=INPLACE, LOCK=NONE` with no blocking fallback. On Percona XtraDB Cluster, a GroundX image with the Percona index change builds without `LOCK=NONE`, and writes to the table pause while the index builds.
  check: set -o pipefail; p=$(sed -n '/^Cashbot releases containing the account process lookup index/,/^The Job.s time limit/p' docs/agents/database-upgrades.md); [ -n "$p" ] && grep -qF 'LOCK=NONE' <<<"$p" && grep -qF 'Percona' <<<"$p" && grep -qiF 'pause' <<<"$p"

## 3. Live proof on a local kind cluster (spike-required, design "External semantics")

- [ ] 3.1 K1 fresh install: on kind, with pxc-operator and pxc-db 1.20.0 and this branch's seed files, `SELECT @@pxc_strict_mode, @@wsrep_on` through `db-cluster-haproxy` returns `MASTER` and `ON`. The GroundX migration Job, using an image with the cashbot-go change, exits 0 and exits 0 again on a rerun. Save the evidence as `.txt` under the workspace `.sdd-state/GX-193/evidence/`. Never print rendered manifests or Secrets.
  check: n/a — human-run live kind-cluster check before merge; no cluster in this worktree
- [ ] 3.2 K2 upgrade: start from the base-branch seed (`ENFORCING`) with non-default passwords from an override file, on an older pxc-db chart where practical. Follow the section from task 2.1 verbatim. Record the Percona pod replaced once (a new pod, restart count 0), `MASTER` afterwards, the chart version and `crVersion` unchanged, the passwords unchanged, and GroundX connecting. If a command or the number of pod replacements differs, amend task 2.1's section and design D3 before merge.
  check: n/a — human-run live kind-cluster check before merge; no cluster in this worktree

## Rollout notes

Merge into `0.3.0` only. Chart 0.3.0 must ship a GroundX image that contains the cashbot-go change; bumping `appVersion` is release work. Existing bundled-Percona installs apply the new guide section, which replaces the Percona pod once, before upgrading GroundX. There are no secret or production values changes.

See workspace `openspec/changes/gx-193-groundx-does-not-start-when-it-uses-the/tasks.md` for cross-service coordination and deferred items.
