# operator-ca-trust Specification

## Purpose
TBD - created by archiving change gx-130-cashbot-go-verify-outbound-https-and-redis-server. Update Purpose after archive.
## Requirements
### Requirement: The operator CA bundle reaches every application workload whenever caSecretName is set
When `fileAccess.caSecretName` is non-empty, every GroundX application workload rendered from `templates/app/` (the Go Deployments, API, Celery, inference, the schema-migration Job and the metrics Deployment) SHALL carry all four of the following, whether `fileAccess.enabled` is true or false:

- the container environment variable `SSL_CERT_FILE` with value `/var/run/groundx/file-access/ca.crt`, read by Go clients;
- the container environment variable `REQUESTS_CA_BUNDLE` with the same value, read by Python `requests` clients;
- the container volume mount `file-access-ca` at `/var/run/groundx/file-access`, read-only;
- the pod volume `file-access-ca` from the Secret named by `fileAccess.caSecretName`, projecting only the key `ca.crt` to the path `ca.crt`.

The `groundx.fileAccess.caEnv`, `groundx.fileAccess.caMount` and `groundx.fileAccess.caVolume` helpers SHALL decide on `fileAccess.caSecretName` alone, and `groundx.fileAccess.caEnv` SHALL be the only place either variable is rendered. `helm/templates/` SHALL be byte-identical to `src/groundx/templates/`. No values key, mount path or volume name is added or renamed, and `REQUESTS_CA_BUNDLE` is the only environment variable added next to `SSL_CERT_FILE`.

Invariant: a workload's CA trust follows `fileAccess.caSecretName` alone, and both variables, the mount and the volume always appear together on the same workloads. A change that edits the helper conditions but leaves any one of the four gated on `fileAccess.enabled`, that adds either variable to a workload without its mount and volume, or that renders `REQUESTS_CA_BUNDLE` where `SSL_CERT_FILE` is absent (or the reverse), does not satisfy it.

Validated by the helm-unittest cases "CA bundle reaches the metrics and Go Deployments while file access is disabled" in `src/groundx/tests/file_settings_test.yaml`, and "summary inference main container trusts the operator CA through both SSL_CERT_FILE and REQUESTS_CA_BUNDLE" and "layout inference init-layout carries the file-access CA env, CA mount and workload secrets" in `src/groundx/tests/inference_test.yaml`, run without `-u`, and by `diff -r src/groundx/templates helm/templates`.

#### Scenario: Summary inference trusts the CA through both variables (polarity: accept and enqueue; catches)
- **GIVEN** the chart with `fileAccess.caSecretName` set to `private-ca`
- **WHEN** `helm unittest -f tests/inference_test.yaml` renders the `summary-inference` Deployment
- **THEN** its main container carries `SSL_CERT_FILE=/var/run/groundx/file-access/ca.crt`, `REQUESTS_CA_BUNDLE=/var/run/groundx/file-access/ca.crt` and the read-only `file-access-ca` mount
- **AND** the case fails when only `SSL_CERT_FILE` is rendered, the state before this change

#### Scenario: CA set with file access disabled reaches metrics and the Go services with both variables (polarity: accept and enqueue; catches)
- **GIVEN** the chart with `fileAccess.enabled` false, `fileAccess.caSecretName` set to `private-ca` and `metrics.enabled` true
- **WHEN** `helm unittest -f tests/file_settings_test.yaml` runs against `templates/app/metrics.yaml` and `templates/app/golang.yaml`
- **THEN** the `metrics` Deployment and the `groundx` Deployment each carry `SSL_CERT_FILE` and `REQUESTS_CA_BUNDLE`, both `/var/run/groundx/file-access/ca.crt`, the read-only `file-access-ca` mount at `/var/run/groundx/file-access`, and the `file-access-ca` volume from Secret `private-ca` with item `ca.crt`
- **AND** the case fails if any of the helpers still requires `fileAccess.enabled`, or if a Deployment carries a variable without its mount and volume

#### Scenario: The init-layout container keeps the CA with both variables (polarity: accept and enqueue)
- **GIVEN** the chart with `tests/files/values.file-access.yaml` (`fileAccess.enabled` true, `caSecretName: file-store-ca`)
- **WHEN** the `layout-inference` Deployment renders
- **THEN** the `init-layout` init container carries `SSL_CERT_FILE` and `REQUESTS_CA_BUNDLE` with the CA path and the `file-access-ca` mount

#### Scenario: CA set with file access enabled keeps today's workloads otherwise unchanged (polarity: accept and enqueue; must not block)
- **GIVEN** the chart with `tests/files/values.file-access.yaml` (`fileAccess.enabled` true, `caSecretName: file-store-ca`)
- **WHEN** the existing `file_settings_test.yaml` cases "gateway uses the shared Go workload with private secret and CA references" and "migration job receives the same credential and trust references on upgrades" run
- **THEN** both pass unchanged: the gateway Deployment and the migration Job still carry `SSL_CERT_FILE` and the `file-store-ca` volume

#### Scenario: Empty caSecretName renders no bundle (polarity: skip unrelated repair path; must not block; backward compatibility during rollout)
- **GIVEN** the chart with `fileAccess.caSecretName` empty, its default
- **WHEN** the `metrics_test.yaml`, `golang_test.yaml` and `inference_test.yaml` suites run without `-u`
- **THEN** they pass against the committed snapshots, and no workload carries `SSL_CERT_FILE`, `REQUESTS_CA_BUNDLE` or a `file-access-ca` volume
- **AND** an install that leaves `caSecretName` empty, including one upgrading from the released 0.2.7 chart, keeps system trust in every workload and sees no rendered change; the in-cluster OpenSearch is trusted separately through `opensearch-tls` (GX-90, `search-tls-operator-certificates`)

#### Scenario: The published mirror carries the same templates (polarity: accept and enqueue)
- **WHEN** `diff -r src/groundx/templates helm/templates` runs after the change
- **THEN** it reports no difference, so a chart packaged from `helm/` delivers the CA the same way

### Requirement: The operator doc states where the CA reaches and what must exist first
`docs/agents/private-file-access.md` SHALL state that a set `caSecretName` delivers the CA bundle to every GroundX application workload, the metrics server and the migration Job included, whether or not file access is enabled, through both `SSL_CERT_FILE` (Go clients) and `REQUESTS_CA_BUNDLE` (Python `requests` clients); that the Secret must exist in the chart namespace before the install or upgrade that sets it, because a missing Secret or `ca.crt` key stops those pods from starting; and that the `ca.crt` bundle must hold the public root CAs plus the private CA, because both variables replace the container's default roots and a bundle with only the private CA breaks calls to public HTTPS endpoints. Its opening paragraph SHALL NOT say, without qualification, that workloads stay unchanged while file access is disabled. The existing guidance on empty-value system trust and restarting consumers after rotation SHALL remain. `docs/upgrades.md` SHALL carry a short section stating that setting `caSecretName` now also sets `REQUESTS_CA_BUNDLE`, that pods carrying the CA restart on upgrade, and that the bundle must be complete; its Redis TLS upgrades section SHALL NOT change.

#### Scenario: The doc describes both variables and the mandatory complete bundle (polarity: accept and enqueue)
- **WHEN** the `private-file-access.md` text is read with line breaks folded to spaces
- **THEN** it contains "whether or not file access is enabled", "the metrics server", "Create the Secret in the chart namespace before", "`REQUESTS_CA_BUNDLE`" and "public root CAs plus the private CA"
- **AND** it no longer contains "remain unchanged while it is disabled. Enabling"

#### Scenario: The upgrade note carries the behavior change and leaves Redis TLS alone (polarity: accept and enqueue; must not block)
- **WHEN** `docs/upgrades.md` is read
- **THEN** a section outside "Redis TLS upgrades" names `REQUESTS_CA_BUNDLE` and `caSecretName`
- **AND** the "Redis TLS upgrades" section does not contain `REQUESTS_CA_BUNDLE`

