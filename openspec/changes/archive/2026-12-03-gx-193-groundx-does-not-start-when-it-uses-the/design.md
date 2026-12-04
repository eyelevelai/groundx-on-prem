## Goals / Non-Goals

See proposal.md for why.

**Goals:**
- New installs that follow the README Percona commands run Percona in `MASTER` strict mode.
- A chart-gate check stops a seed copy from losing the setting, and stops the two copies from drifting apart.
- Existing bundled-Percona installs get a procedure that switches to `MASTER` without touching their passwords or pxc-db chart version.
- The database upgrade guide stops saying every index is built online.

**Non-Goals:**
- No GroundX chart template, `values.yaml` or `values.schema.json` change.
- No change to the operator seed `values.operator.yaml`, the README, the legacy Terraform path, or the node-label work of GX-194.
- No `pxc.size` check in the gate. The single-writer condition is documented, not enforced.
- No bump of `appVersion` to the fixed GroundX image. That is release work.

## Decisions

### D1. Invariant (gate class)

The gate passes only when the Percona server started from each seed copy would run with `pxc_strict_mode` = `MASTER`, and the two copies are byte-identical.

The cheap stand-in is the text `pxc_strict_mode=MASTER` somewhere in the file. A text search accepts that text in a YAML comment, under `haproxy.configuration`, under `[sst]`, or overridden by a second `pxc-strict-mode=ENFORCING` line, and the server would ignore it in every one of those cases. The spec carries the catching cases and a must-not-block case (a real configuration with other options and sections).

### D2. Seed value shape

Both copies gain, as the first key under `pxc:` (the keys there are in alphabetical order):

```yaml
pxc:
  configuration: |
    [mysqld]
    pxc_strict_mode=MASTER
```

- **No chart default is replaced.** In pxc-db 1.20.0, `pxc.configuration` is commented out in `values.yaml:120-124`. `templates/cluster.yaml:155-157` writes `spec.pxc.configuration` only when the value is set. Both were read from `helm pull percona/pxc-db --version 1.20.0` on 2026-12-03.
- **No operator auto-tuning is lost.** The operator calculates `innodb_buffer_pool_size` and `max_connections` only when pod limits are set and the user has not set those options. The seed sets requests, not limits, and does not set those options (Percona operator "Changing MySQL Options", Auto-tuning section).
- **Template syntax is not a risk.** The chart passes the text through Helm's `tpl` (`cluster.yaml:157`). The text contains no `{{`, so it renders as written.

### D3. Existing-install mechanism: `helm upgrade --reuse-values --version <installed>`

The documented procedure:

1. Find the installed chart version: `helm list -n <namespace> --filter '^db-cluster$'`. The CHART column reads, for example, `pxc-db-1.19.1`.
2. Check whether the install already sets `pxc.configuration`, printing only that key: `helm get values db-cluster -n <namespace> -o yaml | yq '.pxc.configuration'`.
3. Check whether a `<cluster>-pxc` Secret exists: `kubectl get secret <cluster>-pxc -n <namespace>`, with the cluster name from `kubectl get pxc -n <namespace>`. If it does, then instead of steps 4 and 5, decode the Secret's `my.cnf` key into a new `$HOME/gx-percona-mycnf` directory created with `mkdir -m 700` (owner-only, and a fixed path so each block can run in its own shell), add the line under `[mysqld]`, check with `grep -iE 'pxc.strict.mode'` that no other spelling of the option remains, write the file back under the `my.cnf` key, delete the directory once the write succeeds or when stopping early, and restart the cluster through Percona's restart or pause page. The guide marks this path as untested.
4. Write a values file that holds only `pxc.configuration`, keeping any existing lines and adding `pxc_strict_mode=MASTER` under `[mysqld]`.
5. Run `helm upgrade db-cluster percona/pxc-db -n <namespace> --version <installed> --reuse-values -f <that file>`.
6. Wait until `kubectl get pxc <cluster>` reports `.status.state` back at `ready` after `initializing`. In the K2 run on 2026-12-03 the state read `error` for about 2 seconds right after step 5 (the operator logged `configmaps "db-cluster-pxc" already exists`), then `initializing`, then `ready`, with no action taken. The guide tells the operator to expect that brief `error`.
7. Run `SELECT @@pxc_strict_mode` through `db-cluster-haproxy`, piping the root password from the `<cluster>-secrets` Secret into the client over stdin, so no password is printed or passed on a command line. The K2 run follows this command verbatim and amends it here and in the guide if it differs.

The steps use the README's release name and namespace as examples and tell the operator to substitute their own.

Why this mechanism:
- **It keeps the passwords and other values.** Helm v3.19.0's `helm upgrade --help` says `--reuse-values` merges the last release's values with any `-f` values, and the new values take priority. The install's own passwords, sizes and node selectors stay, even if the operator edited the seed file in place or no longer has their override files.
- **It keeps the chart version.** Without `--version`, Helm uses the latest chart version (`helm upgrade --help`, lines 5-6). The pxc-db chart sets `crVersion` to the chart's appVersion unless `crVersion` is set (`cluster.yaml:15`). An unpinned upgrade could therefore also upgrade the cluster resource version.
- **The passwords matter.** The pxc-db chart renders the user passwords Secret from `secrets.passwords` (`templates/cluster-secret.yaml`). Re-applying the seed file alone would set every password back to `password`, and GroundX, which still holds the install's own password, would be cut off. That is the failure gate amendment A1 names.

Alternatives considered:
- **Re-apply the seed file plus the install's override files, with `--version`.** Rejected. It needs every file used at install time, and it silently resets values from any file the operator has lost or edited.
- **`kubectl patch pxc <cluster>` on the cluster resource.** Rejected. Helm's stored values would no longer describe the cluster, so `helm get values` would hide the setting from the next person.
- **`SET GLOBAL pxc_strict_mode=MASTER` at runtime, without a restart.** Rejected as the procedure. Percona's strict-mode page says the mode is set in the configuration file or at mysqld startup. A runtime change is not part of the configuration the pod starts from, so it would not survive a restart.

If `pxc.configuration` is already set, the new string replaces the old one; strings are not merged. Step 2 exists for that reason.

If a `<cluster>-pxc` Secret exists, the operator uses it instead of the cluster resource, and the procedure edits the Secret instead. Percona's operator documentation states the order: Secret first, then the cluster resource, then a ConfigMap. The pre-check is for the Secret only. The operator itself creates and manages a ConfigMap named `<cluster>-pxc` from `spec.pxc.configuration` (spike 3 on kind, 2026-12-03: none existed before the upgrade, and the operator created it holding the configuration text afterwards). A hand-made `<cluster>-pxc` ConfigMap therefore stops applying once `pxc.configuration` is set, and the guide tells the operator to copy its options into the values file.

### D4. Where the gate check lives

- **Content check.** A new `.build/bin/verify-percona-seed-values.py`, with unit tests in a new `.build/tests/test_verify_percona_seed_values.py`. Both are wired into `.build/bin/validate-helm.sh`: the tests in the "guard-script unit tests" block (which the gate's orphaned-test check requires), and the check as a step next to the OpenSearch seed check. This follows the repo's convention for a chart-level check (`openspec/config.yaml` context, GX-22 conventions).
- **Byte check.** `values/percona/values.cluster.yaml` is added to `MIRRORED_FILES` in `.build/bin/verify-storage-contract.py`. `verify_mirrors()` already byte-compares that list and fails on drift. A new test in the existing `.build/tests/test_verify_storage_contract.py` proves the new entry rejects a drifted copy.

How the check parses:
- **Reading YAML.** Python's standard library has no YAML parser, PyYAML is not installed locally, and the gate's guard scripts are standard-library only. The check therefore runs `yq -o=json` on each file. CI pins yq v4.53.2 in `.github/workflows/helm-tests.yml:58-65`. It reads the JSON with a duplicate-key hook, because yq passes a repeated mapping key through to its JSON output instead of failing (observed locally with yq v4.53.2 on 2026-12-03).
- **Reading the option text.** The check parses `pxc.configuration` with `configparser`. MySQL's option-file syntax (https://dev.mysql.com/doc/refman/8.4/en/option-files.html, "Option File Syntax") allows `#` and `;` comment lines, `[group]` lines, and `opt_name` or `opt_name=value` lines. `configparser` is set up to match:
  - `=` as the only delimiter.
  - Full-line `#` and `;` comments.
  - Options without a value allowed.
  - No interpolation.
  - `strict=True`, so a repeated section or option fails.
  - Option names lower-cased with `-` mapped to `_`, and a leading `loose_` removed, so `pxc-strict-mode`, `PXC_STRICT_MODE` and `loose-pxc-strict-mode` count as the same option and a second copy fails. This is a gate rule. Folding case and `-` can only turn a pass into a failure. Removing `loose_` also lets a lone `loose-pxc-strict-mode=MASTER` pass, which matches mysqld: it applies a `loose-` option it recognizes as that option.
- **Where the two readers differ, the check fails rather than passing.** These are the differences the check handles:
  - mysqld treats an option written with the `loose-` prefix as the same option when it recognizes the name ([option modifiers](https://dev.mysql.com/doc/refman/8.4/en/option-modifiers.html)), so `loose-pxc-strict-mode=ENFORCING` after `pxc_strict_mode=MASTER` sets the mode to `ENFORCING`. `configparser` alone would store it as a separate option. The name rule above removes the prefix, so the second setting fails as a repeat.
  - mysqld strips leading spaces from option names, so it reads an indented line as an option. `configparser` reads it as part of the previous value. The check rejects any line that starts with whitespace.
  - mysqld accepts a `#` comment in the middle of a line and a quoted value. `configparser` keeps both in the value, so `MASTER # note` or `"MASTER"` fails the exact-value rule.
  - mysqld follows `!include` and `!includedir` lines into other files, which the check cannot read. The check rejects any line that starts with `!`.
  - mysqld group names are not case-sensitive, and mysqld also reads other groups such as `[server]`. The "exactly once in the whole text" rule below catches a second setting under any group name.
- **The rule.** `pxc_strict_mode` appears exactly once in the text, in `[mysqld]`, with the value `MASTER` exactly. The seed is ours, so requiring the exact value costs nothing.
- **Failing closed.** A missing `yq`, a missing or unreadable file, invalid YAML, a YAML document that is not a mapping, or a missing, non-string or empty `pxc.configuration` all exit 1 with the file and the reason. With no arguments, the check verifies both seed copies.

The guard rules are met:
- (a) Every failure path exits non-zero.
- (b) It parses with yq and `configparser`, never with a regex over the file.
- (c) The committed tests carry the must-reject and must-not-block cases from the spec.
- (d) The byte check reuses `verify_mirrors()`.
- (e) The check is Python, so the shell-version rule does not apply.

Alternatives considered:
- **Extend `src/groundx/tests/files/verify-opensearch-tls-values.sh`.** Rejected. It is specific to OpenSearch, it is shell, and it sits in the chart source tree.
- **Put the check inline in `validate-helm.sh`.** Rejected. The repo convention keeps check logic in a testable script.
- **A second byte comparison inside the new script.** Rejected. `verify_mirrors()` already does that.

### D5. Documentation

- **New section.** `docs/agents/database-upgrades.md` gains `## Bundled Percona: switch strict mode to MASTER before upgrading`, placed before `## Failure and rollback`. The README's "Upgrading an Existing Install" (`README.md:609`) and `docs/upgrades.md:5` already link the guide, so neither changes.
- **Citations.** The section cites Percona's primary documentation:
  - Strict mode: https://docs.percona.com/percona-xtradb-cluster/8.4/strict-mode.html. `MASTER` is the same as `ENFORCING` except that explicit table locking, including `GET_LOCK()`, is not validated. It is for clusters where writes are isolated to a single node.
  - Configuration order: https://docs.percona.com/percona-operator-for-mysql/pxc/options.html. The operator uses a `<cluster>-pxc` Secret first, then the cluster resource, then a ConfigMap.
- **Verify command.** The command that reads `@@pxc_strict_mode` must not print or echo a password. The kind upgrade run (K2) pins the exact command, and the guide carries what K2 ran.
- **Index paragraph.** The paragraph at lines 36-50 is rewritten:
  - On MySQL, including managed MySQL, the hook adds the index with `ALGORITHM=INPLACE, LOCK=NONE`, and an unsupported online operation still stops the migration without a blocking fallback.
  - On Percona XtraDB Cluster, a GroundX image with the cashbot-go part of this issue builds the startup indexes and the one column change without `LOCK=NONE`, so writes to each affected table pause while its change builds.
  - The text tells Percona installs to use the GroundX image that chart 0.3.0 ships, names the four affected tables, and says GroundX 0.2.8 and 0.2.9 images stop on Percona with `Error 1845`.

### D6. No ADR

The decisions are local to this change, reversible with the same procedure, and recorded here.

## Existing mechanisms

- **`.build/bin/verify-percona-seed-values.py` (new check).**
  - Closest existing: `src/groundx/tests/files/verify-opensearch-tls-values.sh`, a seed-values content check, and `verify_mirrors()` in `.build/bin/verify-storage-contract.py:217-244`, a byte check.
  - Extending the OpenSearch script would mix two products' rules in one shell script without unit tests.
  - Decision: reuse `verify_mirrors()` for the byte check by adding one `MIRRORED_FILES` entry. Add a new standard-library Python check for the content, following `.build/bin/verify-helm-snapshots.py` and `.build/tests/test_verify_helm_snapshots.py`.
  - Both remain. The OpenSearch script owns OpenSearch seed rules, and the new script owns the Percona strict-mode rule. Neither duplicates the other.
- **`pxc.configuration` (new value in our seed files).** It is an existing pxc-db chart key (D2), not a new config key. No other mechanism in this repo sets Percona server options. Searched `git grep -n -i -E 'percona|pxc|strict.mode'`.
- **Existing-install procedure (new doc section).** The closest is the existing-install procedure pattern in `docs/upgrades.md` (`#upgrading-existing-opensearch`). The new section follows that shape in the guide the README already links for database upgrades. Nothing else in the repo tells operators how to change a Percona setting.
- No new class, table, CI workflow or delivery path.

## External semantics

"`pxc.configuration` reaches mysqld, and an existing cluster's Percona pod is replaced once and comes back in `MASTER`" is **spike-required**. The docs above say where the operator reads options from. They do not prove what our seed and procedure do on a running cluster: that the rendered `spec.pxc.configuration` lands in mysqld, that the operator replaces the single pod exactly once, that `wsrep` stays on, and that `--reuse-values` leaves passwords and `crVersion` alone.

It is proven on a local kind cluster with the Percona operator (pxc-operator and pxc-db 1.20.0, this branch's seed files):
- **K1, fresh install.** `@@pxc_strict_mode` = `MASTER` and `@@wsrep_on` = `ON`. The GroundX migration Job, using an image with the cashbot-go change, exits 0 through `db-cluster-haproxy`, and again on a rerun.
- **K2, upgrade.** The starting install comes from the base-branch seed in `ENFORCING`, with non-default passwords from an override file, on an older pxc-db chart where practical. Following the documented commands verbatim replaces the pod once (a new pod; its restart count stays 0), and it comes back in `MASTER`. The chart version, `crVersion` and passwords are unchanged, and GroundX connects.

The evidence is kept as `.txt` files under the engineering-context `openspec/changes/archive/2026-12-03-gx-193-groundx-does-not-start-when-it-uses-the/evidence/runs/` and is never printed with rendered manifests or secrets. If K2 shows a different number of pod replacements, a container restart, or a lost value, the procedure and this design are amended before merge.

## Risks / Trade-offs

- **[An operator scales Percona above one node while in `MASTER`]** → The lock lives on one node, so two writers could both take it. The guide states the single-writer condition next to the procedure. The gate does not enforce `pxc.size`.
- **[An install keeps its options in a `<cluster>-pxc` Secret]** → Step 3 of the procedure checks for the Secret only and sends the change there. Percona's documentation says to restart the cluster after changing that Secret, so the guide says so too. The Secret path rests on Percona's documentation alone; the planned upgrade run on kind does not exercise it.
- **[Step 5 keeping an older installed pxc-db chart was not exercised]** → The K2 run on 2026-12-03 started from pxc-operator and pxc-db 1.20.0, the newest chart in the repository, because clusters from older pxc-operator 1.19.x charts never became ready on kind: their HAProxy ran at the kind node's open-file limit and every health check timed out. So K2 shows the chart version unchanged at 1.20.0, but not that `--version` keeps a chart older than the latest. That rests on `helm upgrade --help` (D3). K2 also read `crVersion` (1.20.0) only before the procedure. Afterwards the release still showed chart `pxc-db-1.20.0` and set no `crVersion` value, but `crVersion` itself was not read back in that run. Spike 3 read it back as `1.20.0` after the same command on the same chart.
- **[An install keeps options in a hand-made `<cluster>-pxc` ConfigMap]** → The operator creates and manages a ConfigMap of that name from `spec.pxc.configuration`, so a hand-made one stops applying once `pxc.configuration` is set. The procedure does not pre-check for it; step 4 of the guide tells the operator to copy those options into the values file.
- **[The install already sets `pxc.configuration`]** → The new value replaces the old one. Step 2 prints only that key, so the operator can carry it forward without printing passwords.
- **[Replacing the pod takes GroundX's database away]** → With one node, GroundX cannot reach its database until the pod is back. The guide says to schedule the step and to apply it before the GroundX upgrade.
- **[A GroundX 0.2.8 or 0.2.9 image still fails on a fresh Percona database]** → `MASTER` allows the lock, but Percona refuses `LOCK=NONE` (error 1845) in every strict mode tested. Chart 0.3.0 must ship a GroundX image with the cashbot-go change. Bumping `appVersion` is release work outside this change.
- **[Open PR #193 (GX-194) rewrites the same seed files]** → The conflict is in the text only. Whichever PR merges second rebases, and the gate check and `cmp` re-prove the result.
- **[Someone later re-applies the seed file, for example to rotate passwords]** → They get `MASTER` and a pod replacement, and their passwords reset to the published values if the seed file still carries them. That password hazard already exists. The harness rotation command is fixed in the harness part of this issue (gate amendment A7).

## Migration Plan

1. Merge into `0.3.0`. New installs from a checkout of this branch get `MASTER`, and released GroundX charts render the same manifests as before.
2. Before chart 0.3.0 ships, its GroundX image must contain the cashbot-go change. That is release work, tracked on GX-193.
3. Existing installs: follow the new section (the Percona pod is replaced once), then upgrade GroundX.
4. Hosted GroundX uses managed MySQL, not these files, and is unaffected. No dev, staging or production values in this repo change.

Rollback: run the same procedure with `ENFORCING`, which replaces the pod again. GroundX 0.2.7 and later then stop starting on the migration lock again, so in practice rollback means rolling forward.
