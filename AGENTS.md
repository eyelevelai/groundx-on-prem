# AGENTS.md

Keep this file as a table of contents. Detailed rules belong in the linked documents.

| Read when | Documentation |
|---|---|
| Before any work | [Repository guidance](docs/agents/repository-guide.md) |
| Building, testing or opening a PR | [Contributing](CONTRIBUTING.md) and [validation commands](docs/agents/repository-guide.md#how-to-run-and-test) |
| Editing charts or generated files | [Agent boundaries](docs/agents/repository-guide.md#agent-boundaries) and [deployment caveats](docs/agents/repository-guide.md#repo-specific-gotchas) |
| Running cluster, cloud or publishing commands | [Privileged operations](docs/agents/repository-guide.md#privileged-operations) |
| Writing customer documentation or editing the README | [Audience, clarity and content placement](docs/agents/repository-guide.md#customer-facing-documentation) and [advanced Helm settings](CONTRIBUTING.md#operator-documentation) |
| Changing deployment behavior or documentation paths | [On-prem skill maintenance](docs/agents/repository-guide.md#maintaining-the-on-prem-skill) |
| Editing the customer starter | [sample.values.yaml rules](docs/agents/repository-guide.md#customer-starter-values) |
| Planning or changing specifications | [OpenSpec workflow](docs/agents/repository-guide.md#openspec), [configuration](openspec/config.yaml), [active changes](openspec/changes/) and [archived changes](openspec/changes/archive/) |
| Configuring private file access or native image delivery | [File-access deployment contract](docs/agents/private-file-access.md) |
| Configuring authentication | [Identity modes](docs/on-prem-identity.md) |
| Configuring large-file delivery | [Large-file delivery](docs/agents/large-file-delivery.md) |
| Configuring optional post-processing | [Post-processing](docs/agents/post-processing.md) |
| Upgrading the database | [Database migration gate](docs/agents/database-upgrades.md) |
| Sizing the self-hosted summary GPU | [Summary GPU sizing](helm/README.md#summary-gpu-sizing) |
| Managing EKS costs | [EKS cost controls](docs/agents/eks-cost-controls.md) |
| Configuring the extract agent API key | [Extract agent API key](docs/agents/extract-agent-key.md) |
| Troubleshooting DNS | [DNS observability](docs/agents/dns-observability.md) |
