# inference-model-download-lock Specification

## Purpose
TBD - created by archiving change gx-125-interrupted-model-download-hangs-every-later-inference-pod. Update Purpose after archive.
## Requirements
### Requirement: A dead download holder never blocks later pods
The `download-model` init container SHALL serialise the first model download with an OS-released advisory lock taken on a write-opened file descriptor of `download.lock` in the model volume (`exec 9>>"$lock"; flock -n 9`). Because the OS releases a dead holder's lock, a later pod SHALL acquire the lock and download the model without manual cleanup. The script SHALL NOT write or honour the old presence-only `downloading` file; the lock holder SHALL remove a leftover `downloading` file and partial `<base>.tar.*` files before downloading. Polarity: `accept and enqueue`.

#### Scenario: Stale downloading file with no live holder
- **GIVEN** a model volume holding a leftover `downloading` file and a partial part file, and no running download
- **WHEN** a new `download-model` container starts
- **THEN** it acquires the lock, removes `downloading` and the partial part file, downloads every part, writes `complete.<model>` and exits 0
- **AND** it does not wait on the leftover `downloading` file

#### Scenario: No lock and no marker
- **GIVEN** an empty model volume
- **WHEN** a `download-model` container starts
- **THEN** it downloads every part exactly once and writes `complete.<model>`

### Requirement: A live holder is waited on, never stolen from or duplicated
A pod that cannot acquire the lock because another process holds it (silent `flock -n` exit code 1) SHALL print a waiting message, retry every 3 seconds, and, once it acquires the lock, re-check `complete.<model>`: when the marker exists it SHALL exit 0 without downloading. Two pods starting together on an empty volume SHALL download each part once in total. Polarity: `skip unrelated repair path`.

#### Scenario: Waiter behind a live holder
- **GIVEN** one container holding the lock part-way through a download
- **WHEN** a second container starts on the same volume
- **THEN** the second container keeps running and reports that it is waiting, and makes no download request
- **AND** once the holder finishes, the second container exits 0 with the model already complete and without downloading again

#### Scenario: Two concurrent starts
- **GIVEN** an empty model volume
- **WHEN** two `download-model` containers start at the same time
- **THEN** both exit 0, the marker exists, and each part was requested exactly once in total

### Requirement: The lock wait is bounded and fails visibly
The script SHALL stop waiting after 60 minutes (a script constant, `wait_limit=3600`), print a message naming the timeout, and exit non-zero. Polarity: `finalize failure`.

#### Scenario: Waiter outlasts the limit
- **GIVEN** a lock that stays held beyond the limit
- **WHEN** the waiter's elapsed time reaches 3600 seconds
- **THEN** the container exits non-zero with a timeout message and writes no marker

### Requirement: A missing flock fails at once
The script SHALL first exit 0 without downloading when `complete.<model>` already exists, so a missing `flock` never fails a pod whose model volume is complete. When the marker is absent it SHALL check that `flock` exists before any wait and exit non-zero naming `flock` when it is missing. A `flock -n` failure that prints nothing is contention and SHALL be retried every 3 seconds until the 60-minute limit. A `flock -n` failure that prints an error SHALL end the container at once with a non-zero exit and a message carrying that error, without the waiting message, a download request or a marker. Polarity: `reject before state`.

#### Scenario: flock applet missing
- **GIVEN** an image where `flock` is not on the `PATH`
- **WHEN** the container starts on a volume with no `complete.<model>`
- **THEN** it exits non-zero at once with a message naming flock, makes no download request and writes no marker

#### Scenario: flock applet missing but the model is already complete
- **GIVEN** an image where `flock` is not on the `PATH` and a volume holding `complete.<model>`
- **WHEN** the container starts
- **THEN** it exits 0 without any download request and without failing on the missing flock

#### Scenario: flock reports an error
- **GIVEN** a `flock` that prints an error and exits 1
- **WHEN** the container starts on an empty volume
- **THEN** it exits non-zero at once with a message carrying that error, never prints "Download in progress by another pod", makes no download request and writes no marker

#### Scenario: Silent flock failure is contention
- **GIVEN** a `flock` that exits 1 and prints nothing
- **WHEN** the container starts on an empty volume
- **THEN** it keeps running, reports that it is waiting, and makes no download request

### Requirement: A failed download is never marked complete
The script SHALL exit non-zero, and SHALL NOT write `complete.<model>`, when any `wget`, `tar` or `xargs` step fails. `complete.<model>` SHALL be written only after every part downloaded and extracted and the archives were removed, while the lock is still held. Polarity: `finalize failure`.

#### Scenario: Every download fails
- **GIVEN** a volume with no marker and a `wget` that always fails
- **WHEN** the container runs
- **THEN** it exits non-zero after three attempts per part and `complete.<model>` does not exist

#### Scenario: A part is not a valid archive
- **GIVEN** a `wget` that succeeds but writes a file `tar` cannot extract
- **WHEN** the container runs
- **THEN** it exits non-zero and `complete.<model>` does not exist

### Requirement: The lock is taken by file descriptor on a write-opened file
The script SHALL lock with `exec 9>>"$lock"` followed by `flock -n 9` and SHALL NOT use the `flock <path> <command>` form, which busybox opens read-only and which never acquires on EFS. Polarity: `reject before state`.

#### Scenario: Rendered script uses the fd form
- **GIVEN** the rendered `download-model` command of any inference service
- **WHEN** it is compared with the golden snapshots
- **THEN** it opens `exec 9>>"$lock"`, calls `flock -n 9`, and contains no `flock <path> <command>` call

### Requirement: Both chart surfaces render the same script
`src/groundx/templates/app/inference.yaml` and `helm/templates/app/inference.yaml` SHALL render the same `download-model` command for every inference service (layout, ranker, summary), and the hand-patched golden snapshots for `inference_test.yaml` and `ranker_test.yaml` SHALL match the rendered script. Polarity: `reject before state`.

#### Scenario: Mirror drift is caught
- **GIVEN** `helm/` differs from `src/groundx` in the `download-model` command of any inference service
- **WHEN** the chart gate's template mirror check runs
- **THEN** it fails naming `templates/app/inference.yaml`

#### Scenario: Identical surfaces pass
- **GIVEN** both template copies are byte-identical
- **WHEN** the mirror check compares them
- **THEN** the mirror check passes

### Requirement: The upgrade guide documents the upgrade, rollback and failure behaviour
`docs/upgrades.md` SHALL carry a `## Inference model downloads` section, listed in its index, in plain language covering: scale the inference deployments to 0 and wait until their pods are gone before upgrading or rolling back while a first download is in progress; how to recover a pod that cannot load its model because an older chart marked a failed download complete; how an air-gapped install seeds the model volume (the ranker and summary parts and layout's `init-layout` files downloaded on a connected machine, the service scaled to 0 and its pods gone, a short-lived pod that uses the inference Deployment's claim, security settings and image pull credentials, extracting each part into the volume root and creating `complete.<model>` last for ranker and summary, and the layout files copied in under their own names), that an air-gapped cluster re-seeds instead of re-downloading after deleting a false marker, and that an upgrade that changes a model needs the new model seeded first; and that a custom busybox image must include `flock`. The README's `#### Upgrading an Existing Install` SHALL keep the scale-to-0 warning and link that section. Neither SHALL name a chart version. Polarity: `accept and enqueue`.

#### Scenario: Guide section present and complete
- **GIVEN** `docs/upgrades.md` after the change
- **WHEN** the section is extracted
- **THEN** it is non-empty and contains each of the topics above

#### Scenario: README keeps the warning beside the upgrade step
- **GIVEN** the README after the change
- **WHEN** an operator reads `#### Upgrading an Existing Install`
- **THEN** it tells them to scale the inference deployments to 0 and wait before upgrading or rolling back during a first download, and links `docs/upgrades.md#inference-model-downloads`

#### Scenario: Backward compatibility during rollout
- **GIVEN** an old-chart pod and a new-chart pod running against the same volume during a first download
- **WHEN** an operator follows the upgrade guide
- **THEN** the service is scaled to 0 and every inference pod, Terminating ones included, is gone first so the two lock mechanisms never overlap, and a volume already holding `complete.<model>` is skipped by both versions

#### Scenario: Air-gapped false marker is re-seeded
- **GIVEN** an air-gapped cluster whose model volume holds a false `complete.<model>` left by an older chart
- **WHEN** an operator follows the guide's recovery
- **THEN** it tells them to delete the marker and re-seed the volume from a short-lived pod with the service scaled to 0, and does not rely on the next pod downloading the model

