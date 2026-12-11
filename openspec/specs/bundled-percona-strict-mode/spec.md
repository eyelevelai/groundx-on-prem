# bundled-percona-strict-mode Specification

## Purpose
TBD - created by archiving change gx-193-groundx-does-not-start-when-it-uses-the. Update Purpose after archive.
## Requirements
### Requirement: The Percona seed values run Percona in MASTER strict mode
`src/groundx/values/percona/values.cluster.yaml` and its mirror `helm/values/percona/values.cluster.yaml` SHALL set `pxc.configuration` to a my.cnf text whose `[mysqld]` section sets `pxc_strict_mode=MASTER`. That text SHALL set `pxc_strict_mode` exactly once, in `[mysqld]` and in no other section. The two files SHALL be byte-identical. Every other value in the two files SHALL stay as it is on the base branch, including `pxc.size: 1`, `haproxy.enabled: true` and `secrets.passwords`. `bash .build/bin/validate-helm.sh` checks the setting and, through `verify_mirrors()` in `.build/bin/verify-storage-contract.py`, that the two files are byte-identical.

#### Scenario: The seed copy sets MASTER [finalize success]
- **GIVEN** the committed `src/groundx/values/percona/values.cluster.yaml`
- **WHEN** `yq -e '.pxc.configuration == "[mysqld]\npxc_strict_mode=MASTER\n"'` runs on it
- **THEN** it exits 0

#### Scenario: The two copies are byte-identical [finalize success]
- **WHEN** `cmp src/groundx/values/percona/values.cluster.yaml helm/values/percona/values.cluster.yaml` runs
- **THEN** it exits 0

#### Scenario: Other seed values are unchanged [backward compatibility]
- **GIVEN** each seed copy with `pxc.configuration` removed, and the same file at the merge base with `origin/0.3.0`, both read as YAML
- **WHEN** they are compared
- **THEN** they are equal, so passwords, sizes, node selectors and the HAProxy setting are what new installs got before this change

### Requirement: The chart gate fails when a seed copy loses MASTER
`.build/bin/validate-helm.sh` SHALL fail unless `pxc.configuration` in `src/groundx/values/percona/values.cluster.yaml`, read through `yq`, is exactly `[mysqld]` followed by `pxc_strict_mode=MASTER`. `verify_mirrors()` SHALL list `values/percona/values.cluster.yaml` in `MIRRORED_FILES`, so a difference between the two copies fails the gate.

#### Scenario: Gate catches a seed with another strict mode [finalize failure]
- **GIVEN** a seed file whose `pxc.configuration` sets `pxc_strict_mode=ENFORCING`
- **WHEN** the gate's Percona check runs on it
- **THEN** it exits non-zero

#### Scenario: Gate catches MASTER that another line overrides or that sits in the wrong section [finalize failure]
- **GIVEN** a seed file whose `pxc.configuration` adds `pxc-strict-mode=ENFORCING` after `pxc_strict_mode=MASTER`, or sets `pxc_strict_mode=MASTER` only under `[sst]`
- **WHEN** the gate's Percona check runs on it
- **THEN** it exits non-zero

#### Scenario: Gate catches a seed without `pxc.configuration` [finalize failure]
- **GIVEN** a seed file with no `pxc.configuration`
- **WHEN** the gate's Percona check runs on it
- **THEN** it exits non-zero

#### Scenario: Gate catches the two copies drifting apart [finalize failure]
- **GIVEN** a tree where every `MIRRORED_FILES` entry matches on both sides except `values/percona/values.cluster.yaml`
- **WHEN** `verify_mirrors()` runs
- **THEN** it fails with `mirrored file drift: values/percona/values.cluster.yaml`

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

