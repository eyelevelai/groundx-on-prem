# Database migration gate

Upgrades with any Go API or ingestion workload run a database migration Job
before Helm updates normal release resources. This includes worker-only
deployments with `groundx.enabled: false`. The Job uses the image selected by
`groundx.image`, or the normal GroundX image default, with `-migrate-only`.
Use a Cashbot image containing that command and the matching worker schema
checks. Merge/build the Cashbot companion before deploying this chart.

No new config.yaml setting, service or migration image is required. The Job
uses the target release's normal configuration in a separate release-scoped
Secret, never overwriting `config-yaml-map` while old pods are running. It
inherits GroundX image-pull, security, resource, service-account and scheduling
settings and global `cluster.secrets` environment imports. It does not wait
for Redis, search, storage, workspace or queue services.

Database endpoints, credentials, service accounts and image-pull Secrets used
by the hook must already be usable before the upgrade. Provision new external
dependencies separately; a pre-upgrade Job cannot use resources first created
by the regular release phase. Do not combine a database endpoint move with
application rollout without preparing and verifying the target database first.

## First install and upgrade

Fresh installs have no pre-install migration hook. GroundX initializes its
database after backing services become available. Compatible Go workers check
their reader and writer schema before consuming messages. Worker-only fresh
installs require a database prepared by the GroundX migration command.

For upgrades, review the target Cashbot release's database requirements and
test against the actual database engine/version before applying. Routing
columns use instant addition. On MySQL, the returned-extraction index uses
online index creation and consumes database I/O. Percona XtraDB Cluster builds
it without online creation, as described below. Migrations need authorized DDL
privileges and may fail on metadata locks or an unsupported table configuration.

Cashbot releases containing the account process lookup index require
`training_username_status_started_idx (username, status, started_time)` on
`nlp_model_training`. Cashbot owns both fresh table creation and the shared
upgrade SQL. Select a GroundX image containing that migration before upgrading.
No separate chart SQL, configuration field or hook is needed. Fresh API installs
initialize it normally; worker-only fresh installs still require a prepared
database. Updated APIs and Go workers check the index on reader and writer
endpoints before accepting work.

On MySQL, including managed MySQL, the existing `-migrate-only` hook adds the
index with `ALGORITHM=INPLACE, LOCK=NONE`. An incompatible existing index or
unsupported online operation stops migration without a blocking fallback.

Percona XtraDB Cluster refuses `LOCK=NONE` with `Error 1845` in all four of
its strict modes. On Percona, use the GroundX image that chart 0.3.0 ships. It
builds the startup indexes and the one column change without `LOCK=NONE`, so
writes to each affected table pause while its change builds. The affected
tables are `nlp_model_training`, `nlp_model_training_files`,
`file_access_source_bindings` and `file_access_source_history`. GroundX 0.2.8
and 0.2.9 images stop on Percona with `Error 1845`.

On Percona, plan the upgrade in a maintenance window. The pause grows with
table size, mostly `nlp_model_training_files`, and the migration Job runs
before the new pods start, while the previous pods still serve and write to
these tables. Size the window from the measured `-migrate-only` time described
below.

Building the index consumes database I/O and storage, and process writes maintain
it afterward. Validate construction time, query-plan selection and status-list
latency on the actual target engine. Keep the index when rolling application
images back.

The Job's time limit and retry count are chart values:

- `groundx.migration.activeDeadlineSeconds` (default `3600`) is the time limit
  for the whole Job, in seconds.
- `groundx.migration.backoffLimit` (default `2`) is how many times Kubernetes
  starts a new pod after a failed one.

Retries share the deadline. Each attempt waits up to 30 seconds for the GroundX
migration lock and fails if another process still holds it. When the deadline
passes, Kubernetes stops the Job even if retries remain.

Time `-migrate-only` on a restored snapshot of the database before the upgrade.
Set `activeDeadlineSeconds` above the measured time. Row count is context only:
use the measured time, not an estimate from the number of rows. The
groundx-studio-harness on-prem upgrade guide
(`skills/groundx-on-prem/references/upgrades.md` § 2.2) has the commands for a
timing run.

Set `--timeout` above the Job deadline plus the time the rollout needs. With the
default deadline, for example:

```sh
helm upgrade groundx ./src/groundx -n eyelevel -f values.yaml --timeout 70m
```

Helm applies `--timeout` to each operation it waits for, including the
migration Job, not to the upgrade as a whole. A value above the Job deadline is
therefore enough for the migration step; the `70m` example adds margin.

Use the actual release, namespace and approved values. Do not use `--no-hooks`:
it bypasses the pre-rollout ordering protection. Runtime startup checks still
reject incompatible schema, but they cannot preserve the old rollout by
themselves. A chart render proves configuration, not database migration or
successful ingestion.

## Bundled Percona: switch strict mode to MASTER before upgrading

Follow this section if you installed the Percona database with the README
commands (`helm install db-cluster percona/pxc-db ...`). Skip it if GroundX uses
your own MySQL through `db.existing`.

GroundX 0.2.7 and later take a lock (`GET_LOCK`) when they start. Percona's
default strict mode, `ENFORCING`, refuses that lock, so GroundX cannot start.
Percona's `MASTER` mode allows it. Switch Percona to `MASTER` before you upgrade
GroundX. Installs made from a seed file `values.cluster.yaml` that already sets
`pxc_strict_mode=MASTER` need no change.

`MASTER` is safe only while all writes go to one database node, because the
lock exists on one node only. The seed file runs one node (`pxc.size: 1`), and
GroundX writes through `db-cluster-haproxy` (`<db.serviceName>-cluster-haproxy`).
Keep one node while Percona runs in `MASTER`. Percona describes the modes in its
[strict mode documentation](https://docs.percona.com/percona-xtradb-cluster/8.4/strict-mode.html).

The change replaces the Percona pod once: Kubernetes starts a new pod, so the
pod's restart count stays 0. GroundX cannot reach its database until the new pod
is ready. Schedule the change for a quiet period.

Do not run `helm upgrade` with the seed file `values.cluster.yaml` on an
existing install. Its passwords are the published value `password`, so
re-applying it resets the database passwords and cuts GroundX off from its
database. The steps below keep the install's own values and chart version.

The commands use the README's release name `db-cluster` and namespace
`eyelevel`. Replace them with yours.

1. Find the installed pxc-db chart version:

   ```sh
   helm list -n eyelevel --filter '^db-cluster$'
   ```

   The CHART column shows, for example, `pxc-db-1.20.0`. The version is
   `1.20.0`.

2. Check whether the release already sets `pxc.configuration`. This prints only
   that key, because the full values contain passwords:

   ```sh
   helm get values db-cluster -n eyelevel -o yaml | yq '.pxc.configuration'
   ```

   `null` means it is not set.

3. Check whether the cluster keeps its MySQL options in a `<cluster>-pxc`
   Secret. The cluster name is in the NAME column of `kubectl get pxc -n eyelevel`
   (`db-cluster` for the README install):

   ```sh
   kubectl get secret db-cluster-pxc -n eyelevel
   ```

   If the Secret exists, the Percona operator reads MySQL options from it before
   the cluster resource, as described in its
   [configuration documentation](https://docs.percona.com/percona-operator-for-mysql/pxc/options.html).
   The options are stored base64-encoded under the Secret's `my.cnf` key.
   The Secret can hold passwords, so instead of steps 4 and 5, decode them into a
   new directory that only you can read. `mkdir` fails if the directory already
   exists, and then nothing is decoded; if an earlier attempt left it, delete it
   first as described below:

   ```sh
   mkdir -m 700 "$HOME/gx-percona-mycnf" && \
     kubectl get secret db-cluster-pxc -n eyelevel -o jsonpath='{.data.my\.cnf}' | base64 --decode > "$HOME/gx-percona-mycnf/my.cnf"
   ```

   Edit `$HOME/gx-percona-mycnf/my.cnf` and add `pxc_strict_mode=MASTER` under
   `[mysqld]`. Check that `grep -iE 'pxc.strict.mode' "$HOME/gx-percona-mycnf/my.cnf"`
   prints only that line (mysqld also reads `pxc-strict-mode` and `loose-`
   prefixed spellings), then write the file back under the `my.cnf` key:

   ```sh
   kubectl create secret generic db-cluster-pxc -n eyelevel --from-file="$HOME/gx-percona-mycnf/my.cnf" \
     --dry-run=client -o yaml | kubectl apply -f -
   ```

   Once `kubectl apply` succeeds, delete the directory with
   `rm -r -- "$HOME/gx-percona-mycnf"`. If you stop before then, delete it the
   same way, because it holds the Secret's contents.

   Then restart the cluster: Percona's
   [restart or pause page](https://docs.percona.com/percona-operator-for-mysql/pxc/pause.html)
   stops it by setting `spec.pause` to `true` and starts it again with `false`.
   GroundX cannot reach its database while the cluster is stopped. Continue at
   step 6.

   This Secret path has not been tested. Our tests on local Kubernetes (kind)
   clusters used steps 4 and 5.

4. Write a values file, for example `percona-strict-mode.yaml`, that holds only
   `pxc.configuration`. If step 2 printed existing options, keep them and add
   the strict-mode line under `[mysqld]`. The new text replaces the old text;
   Helm does not merge the two.

   ```yaml
   pxc:
     configuration: |
       [mysqld]
       pxc_strict_mode=MASTER
   ```

   The operator writes `pxc.configuration` into a ConfigMap named
   `<cluster>-pxc`, which it creates and manages. If you created a
   `<cluster>-pxc` ConfigMap by hand, its options stop applying once
   `pxc.configuration` is set, so copy them into this file.

5. Upgrade the release. Replace `1.20.0` with the version from step 1:

   ```sh
   helm upgrade db-cluster percona/pxc-db -n eyelevel \
     --version 1.20.0 --reuse-values -f percona-strict-mode.yaml
   ```

   `--reuse-values` keeps the install's passwords and other values.
   `--version` keeps the installed chart; without it, Helm moves to the latest
   pxc-db chart in your repository.

6. Wait for the cluster. Its state changes to `initializing` while the new pod
   starts, then back to `ready`:

   ```sh
   kubectl get pxc db-cluster -n eyelevel -o jsonpath='{.status.state}{"\n"}'
   ```

   Right after step 5, the state can show `error` for a few seconds before it
   changes to `initializing`. This clears on its own and needs no action.

7. Confirm the mode. This passes the root password from the cluster's Secret
   to the MySQL client without printing it:

   ```sh
   kubectl get secret db-cluster-secrets -n eyelevel -o jsonpath='{.data.root}' \
     | base64 --decode \
     | kubectl exec -i -n eyelevel db-cluster-pxc-0 -c pxc -- \
       sh -c 'read -r MYSQL_PWD; export MYSQL_PWD; mysql -h db-cluster-haproxy -uroot -N -e "SELECT @@pxc_strict_mode"'
   ```

   The output must be `MASTER`.

Then upgrade GroundX with the GroundX image that chart 0.3.0 ships, as
described under [First install and upgrade](#first-install-and-upgrade):
`MASTER` allows the lock, but Percona still refuses `LOCK=NONE`. GroundX 0.2.8
and 0.2.9 images stop on Percona with `Error 1845`.

To switch back, repeat steps 4 to 7 with `ENFORCING` in place of `MASTER`, so
the output of step 7 must then be `ENFORCING`. On an install that keeps
its options in the `<cluster>-pxc` Secret, change the line in that Secret
instead and restart the cluster, as in step 3. The pod is replaced again, and
GroundX 0.2.7 and later then stop at startup again.

## Failure and rollback

A failed migration hook stops the upgrade before normal resources are updated.
The Job remains for diagnosis, but Helm deletes its configuration Secret. The
name is the
release name truncated to 46 characters, with `-schema-migration` appended.
Inspect the Job's pod logs and database error; do not print its Secret. Fix the
underlying cause and retry the upgrade. A retry replaces previous hook resources;
save relevant logs first. Successful hooks are removed automatically.

After a Helm timeout, check whether `<release>-schema-migration` is still
running before you run the upgrade again:

```sh
kubectl get job <release>-schema-migration -n <namespace>
```

The status column in that output exists only on newer clusters. To read the
Job's state on any cluster:

```sh
kubectl get job <release>-schema-migration -n <namespace> \
  -o jsonpath='{.status.active} {.status.conditions[?(@.status=="True")].type} {.status.conditions[?(@.type=="Failed")].reason}{"\n"}'
```

`Complete` means it finished after Helm stopped waiting. `Failed` and a reason
mean it failed: `BackoffLimitExceeded` leaves pod logs to read, while
`DeadlineExceeded` may not. Only a number, such as `1`, means it is still
running. `NotFound` means Helm saw it finish and removed it.

When Helm stops waiting, it also deletes the migration Secret, so the Job
cannot start a retry pod. A retry pod that stays in `ContainerCreating` with a
`secret ... not found` event will never start. Run the upgrade again with a
longer `--timeout`.

Running the upgrade again deletes the previous migration Job, even one that is
still running, and starts a new one. Wait until the Job has finished first.

Already applied SQL is not rolled back when the Job fails. The runner resumes
partial additive upgrades. Application rollback retains added columns, indexes
and document receipts. Helm does not restore external database state. Retain
pending-document recovery dependencies when choosing the previous image.

## Argo CD and other GitOps tools

Argo CD renders the chart with `helm template`, so by default it never creates
the migration Job. Set `groundx.migration.gitOps: true` to render the migration
Secret and Job in every render. As with `helm upgrade`, it renders them only
when at least one Go workload is enabled. Argo CD runs Helm `pre-upgrade` hooks
as PreSync hooks, so the Job runs before Argo CD updates any Deployment, on
every full sync, including the first. Argo CD does not run hooks when you sync
only selected resources, so the Job does not run and the new pods start before
the database is migrated. Upgrade with a full sync.

The database, its credentials, the service account and the image pull Secrets
must exist before PreSync. Do not use `groundx.migration.gitOps` for a first
sync with the bundled MySQL: PreSync runs before Argo CD creates it.

The setting does not change `helm install` or `helm upgrade`. Helm runs the Job
only during an upgrade, with or without it.
