## MODIFIED Requirements

### Requirement: The upgrade guide covers the new limits, timing and the opt-in
`docs/agents/database-upgrades.md` SHALL tell operators how to time the migration, size Helm's `--timeout`, how retries and the migration lock interact, what to check after a Helm timeout, and what the opt-in needs. It SHALL NOT state the old 15-minute deadline, say there is no automatic retry, or suggest `--timeout 20m`. It SHALL NOT promise that a retried history build resumes, since that depends on the GroundX image.

The guide SHALL also carry a section headed `## Bundled Percona: switch strict mode to MASTER before upgrading` for installs that use the Percona database from the README. That section SHALL say:
- Switch Percona to `MASTER` before upgrading GroundX. GroundX 0.2.7 and later take a lock at startup that Percona's default `ENFORCING` mode refuses.
- Run a `helm upgrade` of the Percona release with `--reuse-values`, `--version` set to the installed pxc-db chart version (read from `helm list`), and a values file that holds only `pxc.configuration`. This keeps the install's own passwords and other values and its chart version. The section SHALL warn that re-applying the seed file `values.cluster.yaml` resets the passwords to the published `password`, and SHALL NOT show a `helm upgrade` that passes the seed file.
- First check whether the install already sets `pxc.configuration`. If it does, add the strict-mode line to that text, because the new value replaces the old one. Print only that key, never the full values, which contain passwords.
- If the install keeps MySQL options in a `<cluster>-pxc` Secret, put the line there instead. The Percona operator reads that Secret before the cluster resource. The operator creates and manages a ConfigMap named `<cluster>-pxc` from `pxc.configuration`, so options in a hand-made `<cluster>-pxc` ConfigMap stop applying once `pxc.configuration` is set; copy them into the values file.
- The Percona pod is replaced once (Kubernetes starts a new pod, so its restart count stays 0), and GroundX cannot reach its database until the new pod is ready.
- Confirm the change with `SELECT @@pxc_strict_mode`, which returns `MASTER`.
- `MASTER` is safe only while all writes go to one database node. The seed runs one node (`pxc.size: 1`), and GroundX writes through `<serviceName>-cluster-haproxy`.
- Link Percona's own documentation for the strict modes and for the order in which the operator reads configuration.

The guide SHALL say that the migration adds indexes with `ALGORITHM=INPLACE, LOCK=NONE` on MySQL, including managed MySQL. It SHALL say that on Percona XtraDB Cluster, the GroundX image that chart 0.3.0 ships builds the startup indexes and the one column change without `LOCK=NONE`, so writes to each affected table pause while its change builds, and it SHALL name those tables. It SHALL say that GroundX 0.2.8 and 0.2.9 images stop on Percona with `Error 1845`. It SHALL NOT say that every index is built online on every database.

#### Scenario: Guide states each required item
- **WHEN** an operator reads `docs/agents/database-upgrades.md`
- **THEN** it says to time `-migrate-only` on a restored snapshot first and that row count is context only
- **AND** it says to set `--timeout` above the Job deadline plus the rollout, with `--timeout 70m` as the example
- **AND** it says retries share the deadline and that each attempt fails if another process holds the migration lock for more than 30 seconds
- **AND** it says to check whether `<release>-schema-migration` is still running after a Helm timeout before running the upgrade again
- **AND** it says the opt-in needs the database, credentials, service account and image pull Secrets before PreSync and is not for a first sync with the bundled MySQL

#### Scenario: Old limits are gone from the guide
- **WHEN** `docs/agents/database-upgrades.md` is searched
- **THEN** it does not contain `15-minute deadline`, `no automatic retry` or `--timeout 20m`

#### Scenario: Guide gives the bundled-Percona procedure [finalize success]
- **WHEN** the section `## Bundled Percona: switch strict mode to MASTER before upgrading` is extracted from the guide
- **THEN** it is not empty
- **AND** it contains `pxc_strict_mode=MASTER`, `--reuse-values`, `--version`, `helm list`, `SELECT @@pxc_strict_mode`, `-pxc` (for the Secret precedence), `pxc.size: 1`, and links to `docs.percona.com/percona-xtradb-cluster/8.4/strict-mode.html` and `docs.percona.com/percona-operator-for-mysql/pxc/options.html`

#### Scenario: Procedure never re-applies the seed file over an existing install [reject before state]
- **WHEN** the same section is searched for a command line that passes `values.cluster.yaml` with `-f`
- **THEN** there is none, so following the section cannot reset the install's passwords

#### Scenario: Guide stops saying every index is built online
- **WHEN** the paragraphs from `Cashbot releases containing the account process lookup index` up to `The Job's time limit` are read
- **THEN** they mention `LOCK=NONE` and `Percona`, and say that writes pause while the index builds on Percona
