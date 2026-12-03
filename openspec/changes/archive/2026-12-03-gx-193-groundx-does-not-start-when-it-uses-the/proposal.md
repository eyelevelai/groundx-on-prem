## Why

Since GroundX 0.2.7, GroundX does not start on the Percona MySQL database that the README installs (`helm install db-cluster percona/pxc-db -f helm/values/percona/values.cluster.yaml`, `README.md:411-414`). On every start the GroundX migration takes a `GET_LOCK` lock, and Percona refuses it under its default strict mode with `Error 1105 ... prohibits use of GET_LOCK with pxc_strict_mode = ENFORCING` (GX-193). Our Percona seed values do not set a strict mode, so every bundled-Percona install runs in that default (`src/groundx/values/percona/values.cluster.yaml:36-45` has no `configuration` key).

The strict mode is `MASTER`, not the `PERMISSIVE` the ticket body names. Ben asked to try `MASTER` (comment d43dad50), and a local run on 2026-12-03, with `LOCK=NONE` removed from the GroundX migration, started GroundX on Percona 8.4.8 under `MASTER` on a new database and again on the same database, with no warnings (comment b15a167d). `MASTER` is safe only while every write goes to one database node, because the lock lives on one node. The shipped settings run one node.

## What Changes

- **Both Percona seed files set strict mode `MASTER`.** `src/groundx/values/percona/values.cluster.yaml` and its mirror `helm/values/percona/values.cluster.yaml` gain `pxc.configuration` holding a `[mysqld]` section with `pxc_strict_mode=MASTER`. The two files stay byte-identical. The pxc-db 1.20.0 chart leaves `pxc.configuration` commented out in its defaults (`values.yaml:121-124` in `pxc-db-1.20.0.tgz`) and renders it into the cluster resource only when it is set (`templates/cluster.yaml:155-157`), so the new key replaces no chart default.
- **A gate check keeps the setting and the mirror in place.** `.build/bin/validate-helm.sh` fails when either seed file lacks `pxc_strict_mode=MASTER` under `[mysqld]` in `pxc.configuration`, or when the two files differ. The check reads the files as YAML rather than matching text, fails closed when it cannot read them, and ships one input it must reject and one it must accept. Where the existing mirror check (`MIRRORED_FILES` in `.build/bin/verify-storage-contract.py:144`) can cover the byte comparison, the change reuses it instead of adding a second one.
- **The database upgrade guide gains an existing-install procedure.** `docs/agents/database-upgrades.md`, which the README's "Upgrading an Existing Install" section already links (`README.md:609`), tells operators with bundled Percona to switch it to `MASTER` before upgrading GroundX:
  - Keep the install's own values. Re-applying the seed file alone resets `secrets.passwords` to the published `password` (`values.cluster.yaml:47-55`) and cuts GroundX off from its database. The step must also keep the installed pxc-db chart version, because the README installs it without `--version`. The design picks between a `helm upgrade` that passes the install's override files and `--version <installed>`, and a patch of the Percona cluster resource.
  - Expect the Percona pod to be replaced once (a new pod; its restart count stays 0); the kind upgrade test confirms this. With one node, GroundX cannot reach its database until the new pod is ready, so schedule the step.
  - Confirm the change with `SELECT @@pxc_strict_mode`, which must return `MASTER`.
  - Keep one writer: `pxc.size` stays 1 and GroundX writes through `<name>-cluster-haproxy`.
  - If the install sets Percona configuration in a `<cluster>-pxc` Secret, that Secret wins over the cluster resource, so the setting goes there.
- **The guide stops saying every index is built online.** `docs/agents/database-upgrades.md:39-50` says the migration adds the index with `ALGORITHM=INPLACE, LOCK=NONE` and stops "without a blocking fallback". On Percona, a GroundX image with the cashbot-go part of GX-193 builds its indexes without `LOCK=NONE`, so writes to that table pause while the index builds. Plain and managed MySQL keep `LOCK=NONE`.
- **`docs/upgrades.md`** may link to the new procedure from its database line (`docs/upgrades.md:5`).
- **Unchanged:** `README.md` (public marketing; its install command reads the seed file), every GroundX chart template, `values.yaml` and `values.schema.json`, the operator seed `values.operator.yaml`, the node-label work of GX-194, and the legacy Terraform path.

Not breaking: no GroundX chart value or template changes, and the seed files are inputs to the separate Percona charts.

## Capabilities

### New Capabilities
- `bundled-percona-strict-mode`: the shipped Percona seed values run Percona in `MASTER` strict mode on one writer node, both copies stay identical, and the chart gate fails when either condition breaks.

### Modified Capabilities
- `database-upgrade-gate`: the requirement "The upgrade guide covers the new limits, timing and the opt-in" also requires the bundled-Percona procedure (switch to `MASTER` before upgrading GroundX, keep the install's passwords and pxc-db chart version, the Percona pod replaced once, verify with `SELECT @@pxc_strict_mode`, the single-writer condition and the Secret precedence) and says that on Percona the migration builds indexes without `LOCK=NONE`.

## Impact

- **Files:** both `values/percona/values.cluster.yaml` copies, `.build/bin/validate-helm.sh` plus the check it calls and that check's fixtures, `docs/agents/database-upgrades.md`, optionally `docs/upgrades.md`, and spec deltas for the two capabilities above.
- **Depends on the cashbot-go part of GX-193.** `MASTER` allows the lock, but Percona refuses `LOCK=NONE` in every strict mode tested (error 1845). A GroundX 0.2.8 or 0.2.9 image therefore still fails on a fresh Percona database after this change. Chart 0.3.0 must ship a GroundX image that contains the cashbot-go fix. Bumping `appVersion` is release work outside this change.
- **Blast radius:**
  - New installs that follow the README with a checkout carrying this change start Percona in `MASTER`.
  - Existing installs change nothing until an operator follows the new procedure. The procedure replaces the single Percona pod once, and GroundX loses its database for that time.
  - Anyone who re-applies the seed file later, for example to rotate passwords, also switches to `MASTER` and replaces the pod.
  - GroundX releases render the same manifests as before. Hosted GroundX uses managed MySQL, not these files, and is not affected.
  - Open PR #193 (GX-194, into `0.3.0`) rewrites the same two seed files. The conflict is in the text only, and whichever PR merges second rebases.
- **Environments:** self-hosted customer clusters with the bundled Percona. No dev, staging or production values in this repo change. Testing uses Docker and a local kind cluster with the Percona operator: a fresh install, and an upgrade that starts from non-default passwords and an older chart where practical.
- **Data and stateful resources:** no stored data changes. Strict mode is a server setting, applied when the Percona pod is replaced. The data volume is kept across the replacement.
- **Rollback and roll-forward:** switching the setting back to `ENFORCING` with the same procedure replaces the pod again, after which GroundX 0.2.7 and later stop starting again on the migration lock. Rollback therefore means rolling forward. If `MASTER` itself causes a problem, the alternative in the ticket is to replace `GET_LOCK` with a lock that strict mode allows, in cashbot-go.
- **Open design questions:** none needing brainstorming. The design picks the existing-install mechanism (overrides with a pinned chart version, or a cluster resource patch) and where the gate check lives, and cites Percona's own documentation for the strict-mode and Secret-precedence facts the guide states.
