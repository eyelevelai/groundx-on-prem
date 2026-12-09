# eks-cluster-version-config Specification

## Purpose
TBD - created by archiving change gx-37-groundx-on-prem-eks-terraform-ignores-the-configured. Update Purpose after archive.
## Requirements
### Requirement: The operator-configured Kubernetes version reaches the EKS module as `cluster_version`
The `environment_internal` variable in `terraform/aws/variables.tf` SHALL carry an optional
Kubernetes-version key, and its value SHALL be passed to `module "eyelevel_eks".cluster_version`
in `terraform/aws/eks/eks.tf`. This wiring is verified by code review; no automated check asserts
it (see the testing requirement below). A test that only asserts a variable equals the value it
was given proves nothing about this wiring, because Terraform's mock provider reports the
module's resulting resource attribute as unknown at plan time (see `design.md` D3).

Polarity: finalize success — the configured value must be the one that lands on the resource,
not merely a value the plan re-states.

#### Scenario: The module call passes the configured value
- **WHEN** `terraform/aws/eks/eks.tf`'s `module "eyelevel_eks"` block is reviewed
- **THEN** its `cluster_version` argument is `var.environment_internal.eks_version`

### Requirement: `setup-eks` emits the cluster's actual running version for an existing cluster
When the target EKS cluster already exists, `terraform/aws/setup-eks` SHALL look up the
cluster's actual running Kubernetes version (via the AWS EKS API) and write that value into the
generated `env.tfvars`, instead of the declared default. Re-running the generator against a live
cluster MUST NOT silently reintroduce a stale/lower version that could trigger a rejected
downgrade or an unintended managed-node-group rollout.

Polarity: reject before state — regenerating config for a live cluster must not create a
version-downgrade state; the written value must match what is already running.

#### Scenario: Existing cluster generates its own running version, not the stale default
- **WHEN** `setup-eks` runs against a cluster name that already has a running EKS cluster whose
  actual version differs from the declared default (`1.35`)
- **THEN** the generated `env.tfvars` sets the version key to the cluster's actual running
  version (as read via the AWS EKS API) and **not** to `1.35`

### Requirement: `terraform/aws/`'s supported status is documented consistently
`README.md`, its linked `terraform/aws/README.md` and `docs/agents/repository-guide.md` SHALL describe `terraform/aws/`'s supported status consistently with
each other and with its actual, currently-deployed state on this branch: an optional path for
provisioning AWS infrastructure (a VPC and/or EKS cluster) ahead of the Helm install, and the
supported path for maintaining AWS infrastructure already provisioned through it. Neither document
may claim this path is retired, or scope it to existing deployments only — the November 4, 2025
migration retired the previous hybrid terraform-helm approach to deploying the *application* onto
the cluster (now a pure Helm release), not Terraform's role in provisioning or maintaining the
underlying AWS infrastructure.

#### Scenario: README and repository guidance agree on supported status
- **WHEN** `README.md`'s "Terraform Deployment (terraform/aws/)" section and `docs/agents/repository-guide.md`'s
  Terraform description are read together
- **THEN** both describe `terraform/aws/` the same way: optional for provisioning new AWS
  infrastructure and supported for maintaining existing AWS infrastructure it created — neither
  contradicts the other, neither claims retirement, and neither scopes the path to existing
  deployments only

### Requirement: Documentation names the version's owner, bump process, and EKS upgrade/extended-support policy
Documentation SHALL name who owns the declared default version and bumps it, describe the
bump process tied to the EKS support calendar, and state both outcomes of AWS's EKS upgrade
policy at the end of standard support (`EXTENDED`: paid extended support at an additional
per-cluster hourly cost; `STANDARD`: a forced upgrade to the next supported version, with no
extended-support period) — since this module leaves the policy unset and does not itself
determine which outcome a given cluster gets.

#### Scenario: Owner, bump process, and upgrade policy are documented
- **WHEN** an operator or maintainer reads the added documentation for the version key
- **THEN** it names an owner (or ownership rule) for the declared default, describes when/how it
  is bumped relative to the EKS support calendar, and states both the `EXTENDED` (paid,
  cost-bearing) and `STANDARD` (forced upgrade) outcomes of AWS's upgrade policy

### Requirement: Documentation gives operators an existing-cluster adoption procedure
Documentation SHALL tell an operator adopting the version key on an already-existing cluster to:
read the cluster's actual running version before setting the key, that EKS does not support
control-plane downgrades, that the same value also drives managed node group AMI selection, and
to review `terraform plan` output before it is applied (since `bin/environment eks` auto-approves).

#### Scenario: Existing-cluster adoption note is present and complete
- **WHEN** an operator reads the documentation for opting into the version key on a cluster that
  already exists
- **THEN** it instructs reading the actual running version first, states that EKS rejects
  control-plane downgrades, states that the value also affects managed node group AMI selection,
  and instructs reviewing the plan before applying

### Requirement: Tests guard only the logic whose regression would harm a live cluster
The existing Terraform test SHALL verify the default EKS version. The installer tests SHALL cover fresh state, an existing cluster, the selected region and unreadable state or version.

#### Scenario: Lookup fails for an existing cluster
- **WHEN** setup cannot read state or the existing cluster version
- **THEN** it stops before generating replacement inputs.

### Requirement: AGENTS.md points hosted-production AWS changes at the production infra record
`AGENTS.md` SHALL link to `docs/agents/repository-guide.md` for repository rules. That guide SHALL carry one bullet under `## Agent boundaries`, directly after the `terraform/aws/` bullet, that tells a reader never to change GroundX hosted production AWS by hand, to record every change in `groundx-production-infra` in the same change (adding the resource if it is missing), and to apply through whatever currently manages the resource because adoption is partial. The bullet SHALL be scoped to GroundX hosted production only: it MUST NOT claim or imply that `terraform/aws/` is retired or limited, and MUST NOT contain a ticket id, internal link, account id, or ARN.

Polarity: skip unrelated repair path — the bullet adds a pointer only; the `terraform/aws/` bullet and the README section keep their current meaning.

#### Scenario: The pointer is present and scoped to hosted production
- **WHEN** the `## Agent boundaries` section of `docs/agents/repository-guide.md` is read
- **THEN** the bullet after the `terraform/aws/` bullet names `groundx-production-infra` and GroundX hosted production, and the `terraform/aws/` bullet still describes that path as optional for provisioning and supported for maintaining AWS infrastructure provisioned through it

#### Scenario: The pointer does not retire terraform/aws
- **WHEN** the new bullet and the `terraform/aws/` bullet are read together
- **THEN** nothing states or implies that `terraform/aws/` is retired, deprecated, or limited to existing deployments

### Requirement: Terraform selects the basic installation version
Terraform SHALL default the EKS module version to 1.35 when the environment version is omitted or null. An explicit version SHALL take precedence. Fresh setup runs SHALL rely on the Terraform default.

#### Scenario: New search or ingest installation
- **WHEN** setup finds no EKS cluster in readable state
- **THEN** the generated environment has no version override and Terraform requests 1.35.

#### Scenario: Existing installation uses Terraform directly
- **WHEN** the operator pins the running version in the environment
- **THEN** Terraform targets the pinned version.
