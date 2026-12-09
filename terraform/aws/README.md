# AWS infrastructure with Terraform

`terraform/aws/` is an optional path for provisioning AWS infrastructure (a VPC and/or an EKS
cluster) ahead of the Helm install in the [main README](../../README.md#helm-installation); see [Deployment](../../README.md#what-is-groundx-on-prem)
step 1. It is also the supported path for maintaining AWS infrastructure already provisioned
through it. As of November 4, 2025, the previous **hybrid terraform-helm approach to deploying the
GroundX application itself** was retired in favor of a pure Helm release; that change is about how
the application is installed onto a cluster, not about Terraform's role in provisioning the
cluster, which is unaffected and remains supported for both new and existing AWS installs.

## Accessing Legacy Scripts
If you would like to access the legacy terraform scripts, they can be pulled from [legacy-terraform-deployment](https://github.com/eyelevelai/groundx-on-prem/releases/tag/legacy-terraform-deployment).

## EKS CPU and monitoring cost controls

CPU-only nodes default to gp3 disks and one unavailable node per update. CloudWatch keeps enhanced Container Insights enabled and Application Signals disabled. See [EKS cost controls](../../docs/agents/eks-cost-controls.md) before applying these settings to an existing cluster.

## Optional EKS Node Diagnostics

AWS EKS deployments managed by the bundled Terraform (new or existing) can enable default-off
diagnostics with one setting. See [EKS Node Diagnostics](../../docs/eks-node-diagnostics.md).

## EKS Cluster Version Configuration

The Terraform default for `environment_internal.eks_version` is `1.35` in
`terraform/aws/variables.tf`. Fresh installs inherit it. An installation can override
it in `env.tfvars` by setting `environment_internal = { eks_version = "X.Y" }`
to a supported version. GroundX on-prem maintainers update the default before its
[AWS standard support period](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-version-support.html) ends.

**What happens when standard support ends.** This module does not set an [EKS upgrade
policy](https://docs.aws.amazon.com/eks/latest/APIReference/API_UpgradePolicyRequest.html), so the
outcome depends on the policy the cluster ends up with (AWS's own default for newly created
clusters is `EXTENDED`; an existing cluster this Terraform now maintains may already carry a
different policy set outside this repo):

- **`EXTENDED`**: the cluster keeps running its current version past standard support, at an
  additional per-cluster hourly cost ([EKS pricing](https://aws.amazon.com/eks/pricing/)), until it
  reaches its extended-support end date.
- **`STANDARD`**: there is no paid extended-support period; AWS force-upgrades the cluster to the
  next supported version once standard support ends, whether or not that upgrade was planned.

Know which policy your cluster has (`aws eks describe-cluster --name <cluster> --query
cluster.upgradePolicy`) so you know which of these two outcomes to expect, and budget for it.

**Existing clusters.** Direct Terraform plans with an omitted or null version now target
1.35. For an existing cluster on another version, pin its running version in
`env.tfvars` before the first plan with this release. The interactive `setup-eks`
generator reads existing state and pins the running version from EKS when regenerating
the file. It stops if state or the existing version cannot be read.

1. Read the cluster's actual running version first: `aws eks describe-cluster --name <cluster>
   --query cluster.version --output text`. EKS does not support control-plane downgrades, so
   setting a lower version than what is running is rejected.
2. Know that this same value also drives every EKS-managed node group's AMI release selection
   (`groundx-on-prem`'s node groups don't override it, so they inherit the cluster's resolved
   version). Changing it can trigger a managed-node-group rollout, not just a control-plane
   change.
3. Review `terraform -chdir=terraform/aws/eks plan` before applying. `bin/environment eks` calls
   `terraform apply --auto-approve` with no confirmation gate, so the plan output is the only
   review point before a version change takes effect.
