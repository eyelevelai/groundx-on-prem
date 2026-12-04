# bundled-percona-strict-mode Specification

## Purpose
TBD - created by archiving change gx-193-groundx-does-not-start-when-it-uses-the. Update Purpose after archive.
## Requirements
### Requirement: The Percona seed values run Percona in MASTER strict mode
`src/groundx/values/percona/values.cluster.yaml` and its mirror `helm/values/percona/values.cluster.yaml` SHALL set `pxc.configuration` to a my.cnf text whose `[mysqld]` section sets `pxc_strict_mode=MASTER`. That text SHALL set `pxc_strict_mode` exactly once, in `[mysqld]` and in no other section. The two files SHALL be byte-identical. Every other value in the two files SHALL stay as it is on the base branch, including `pxc.size: 1`, `haproxy.enabled: true` and `secrets.passwords`. `python3 .build/bin/verify-percona-seed-values.py` checks the setting, `verify_mirrors()` in `.build/bin/verify-storage-contract.py` checks that the two files are byte-identical, and `bash .build/bin/validate-helm.sh` runs both.

#### Scenario: Both seed copies set MASTER [finalize success]
- **GIVEN** the two committed `values/percona/values.cluster.yaml` files
- **WHEN** `python3 .build/bin/verify-percona-seed-values.py` runs with no arguments
- **THEN** it exits 0 and names both files as checked

#### Scenario: The two copies are byte-identical [finalize success]
- **WHEN** `cmp src/groundx/values/percona/values.cluster.yaml helm/values/percona/values.cluster.yaml` runs
- **THEN** it exits 0

#### Scenario: Other seed values are unchanged [backward compatibility]
- **GIVEN** each seed copy with `pxc.configuration` removed, and the same file at the merge base with `origin/0.3.0`, both read as YAML
- **WHEN** they are compared
- **THEN** they are equal, so passwords, sizes, node selectors and the HAProxy setting are what new installs got before this change

### Requirement: The chart gate fails when a seed copy loses MASTER
`.build/bin/validate-helm.sh` SHALL run `.build/bin/verify-percona-seed-values.py` and its unit tests `.build/tests/test_verify_percona_seed_values.py`. The check SHALL pass only when the Percona server started from a seed copy would run with `pxc_strict_mode` set to `MASTER`. It SHALL read each file as YAML through `yq` and parse `pxc.configuration` as an option file. It SHALL NOT match text anywhere in the file. It SHALL exit non-zero, naming the file and the reason, when any of these holds:
- `yq` is missing, or a file is missing, unreadable or not valid YAML.
- A YAML mapping in the file repeats a key.
- `pxc.configuration` is absent, not a string or empty.
- The option text has a line that starts with whitespace, has an `!include` or `!includedir` line, or cannot be parsed.
- `pxc_strict_mode` appears outside `[mysqld]`, more than once, or with a value other than `MASTER`. Names that differ only in letter case or in dash versus underscore count as the same option.

`verify_mirrors()` SHALL list `values/percona/values.cluster.yaml` in `MIRRORED_FILES`, so a difference between the two copies fails the gate.

#### Scenario: Gate catches MASTER written only where Percona does not read it [finalize failure]
- **GIVEN** a seed file with no `pxc.configuration`, where `pxc_strict_mode=MASTER` appears only in a YAML comment and in `haproxy.configuration`
- **WHEN** the check runs on it
- **THEN** it exits non-zero and reports that `pxc.configuration` is missing
- **AND** it does not report the file as passing, even though a text search for `pxc_strict_mode=MASTER` would find it

#### Scenario: Gate catches a second strict-mode setting that overrides MASTER [finalize failure]
- **GIVEN** a `pxc.configuration` whose `[mysqld]` section sets `pxc_strict_mode=MASTER` and also `pxc-strict-mode=ENFORCING`
- **WHEN** the check runs on it
- **THEN** it exits non-zero and reports the repeated option

#### Scenario: Gate rejects each other malformed seed [finalize failure]
- **GIVEN** a seed file whose strict mode is `ENFORCING`, whose `pxc_strict_mode=MASTER` sits only under `[sst]`, whose option text has an indented line, whose option text has an `!includedir` line, that repeats the `pxc:` key, that is not valid YAML, whose `pxc.configuration` is a number, or that does not exist
- **WHEN** the check runs on it
- **THEN** it exits non-zero for each, naming the file and the reason

#### Scenario: Gate fails closed when it cannot read YAML [finalize failure]
- **GIVEN** a valid seed file and no `yq` at the configured path
- **WHEN** the check runs
- **THEN** it exits non-zero and says `yq` was not found, and does not report the file as passing

#### Scenario: Gate catches the two copies drifting apart [finalize failure]
- **GIVEN** a tree where every `MIRRORED_FILES` entry matches on both sides except `values/percona/values.cluster.yaml`
- **WHEN** `verify_mirrors()` runs
- **THEN** it fails with `mirrored file drift: values/percona/values.cluster.yaml`

#### Scenario: Gate passes a real configuration that carries other options [must not block]
- **GIVEN** a seed file whose `pxc.configuration` has a `[mysqld]` section with `wsrep_debug=CLIENT`, `wsrep_provider_options="gcache.size=1G; gcache.recover=yes"`, a full-line comment and `pxc_strict_mode=MASTER`, plus an `[sst]` section with its own options
- **WHEN** the check runs on it
- **THEN** it exits 0

### Requirement: The seed setting reaches the running Percona server
A new install that follows the README Percona commands with these seed files SHALL run Percona with `@@pxc_strict_mode` = `MASTER` and Galera replication on (`wsrep_on` = `ON`). The setting SHALL NOT replace any value the pxc-db chart sets by default. An existing install switched with the procedure in `docs/agents/database-upgrades.md` SHALL replace its Percona pod once (a new pod whose restart count stays 0), come back in `MASTER`, and keep its passwords and installed pxc-db chart version. This is verified on a local kind cluster with the Percona operator, and the result is kept as evidence. It is not a committed test, because it needs a running cluster.

#### Scenario: Fresh install starts in MASTER [finalize success]
- **GIVEN** a kind cluster with pxc-operator and pxc-db 1.20.0 installed with these seed files
- **WHEN** the Percona pod is ready and `SELECT @@pxc_strict_mode, @@wsrep_on` runs through `db-cluster-haproxy`
- **THEN** it returns `MASTER` and `ON`
- **AND** the GroundX migration Job using an image with the cashbot-go change for this issue exits 0, and exits 0 again when it runs a second time

#### Scenario: Existing ENFORCING install switches once and keeps its passwords [finalize success]
- **GIVEN** a kind cluster running pxc-db installed from the base-branch seed file, so Percona is in `ENFORCING`, with non-default passwords from an override file
- **WHEN** the operator follows the documented procedure
- **THEN** the Percona pod is replaced once (a new pod, restart count 0) and `SELECT @@pxc_strict_mode` returns `MASTER`
- **AND** the pxc-db chart version, the cluster's `crVersion` and the stored passwords are unchanged, and GroundX connects with its existing credentials

