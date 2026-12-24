# ENVIRONMENT

variable "environment" {
  description         = "Environment information for the Kubernetes cluster"
  type                = object({
    cluster_role_arns = list(object({
      arn             = string
      name            = string
    }))
    region            = string
    security_groups   = list(string)
    ssh_key_name      = string
    stage             = string
    subnets           = list(string)
    vpc_id            = string
  })
}

variable "environment_internal" {
  description   = "Environment internal settings"
  type          = object({
    eks_version = optional(string)
  })
  default       = {}
}

variable "node_diagnostics" {
  description = "Optional EKS node diagnostics. Disabled unless explicitly enabled."
  type = object({
    enabled = optional(bool, false)
  })
  default = {}
}

variable "cloudwatch_agent_resources" {
  description = "Optional Kubernetes requests and limits by CloudWatch agent name (cloudwatch-agent or coredns-metrics). Omit to keep the add-on defaults."
  type = map(object({
    requests = map(string)
    limits   = map(string)
  }))
  default = {}
}

variable "dns_observability" {
  description = "Optional CoreDNS metrics collection. Disabled unless explicitly enabled."
  type = object({
    enabled = optional(bool, false)
  })
  default = {}
}

variable "eks_kms_source_policy_documents" {
  description = "Optional existing policy documents to merge into the EKS cluster KMS key policy."
  type        = list(string)
  default     = []
}

variable "autoscaler_internal" {
  type           = object({
    chart        = object({
      name       = string
      repository = string
      version    = string
    })
    resources    = object({
      limits     = object({
        cpu      = number
        memory   = string
      })
      requests   = object({
        cpu      = number
        memory   = string
      })
    })
  })
  default        = {
    chart        = {
      name       = "cluster-autoscaler"
      repository = "https://kubernetes.github.io/autoscaler"
      version    = "9.29.0"
    }
    resources    = {
      limits     = {
        cpu      = 0.2
        memory   = "512Mi"
      }
      requests   = {
        cpu      = 0.1
        memory   = "128Mi"
      }
    }
  }
}

variable "node_replicas" {
  description = "Optional overrides for node group sizes (desired, min, max). If set, these take precedence over nodes.node_groups.*."
  type = object({
    cpu_memory = object({
      desired_size = number
      min_size     = number
      max_size     = number
    })
    cpu_only = object({
      desired_size = number
      min_size     = number
      max_size     = number
    })
    gpu_layout = object({
      desired_size = number
      min_size     = number
      max_size     = number
    })
    gpu_ranker = object({
      desired_size = number
      min_size     = number
      max_size     = number
    })
    gpu_summary = object({
      desired_size = number
      min_size     = number
      max_size     = number
    })
  })
  default = {
    cpu_memory = {
      desired_size = null
      min_size     = null
      max_size     = null
    }
    cpu_only = {
      desired_size = null
      min_size     = null
      max_size     = null
    }
    gpu_layout = {
      desired_size = null
      min_size     = null
      max_size     = null
    }
    gpu_ranker = {
      desired_size = null
      min_size     = null
      max_size     = null
    }
    gpu_summary = {
      desired_size = null
      min_size     = null
      max_size     = null
    }
  }
}


variable "nodes" {
  description                   = "EKS compute resource information"
  type                          = object({
    node_groups                 = object({
      cpu_memory_nodes          = object({
        ami_type                = string
        desired_size            = number
        ebs                     = object({
          delete_on_termination = bool
          encrypted             = bool
          iops                  = number
          kms_key_id            = string
          snapshot_id           = string
          throughput            = number
          volume_size           = string
          volume_type           = string
        })
        instance_types          = list(string)
        max_size                = number
        min_size                = number
      })
      cpu_only_nodes            = object({
        ami_type                = string
        desired_size            = number
        ebs                     = object({
          delete_on_termination = bool
          encrypted             = bool
          iops                  = number
          kms_key_id            = string
          snapshot_id           = string
          throughput            = number
          volume_size           = string
          volume_type           = string
        })
        instance_types          = list(string)
        max_size                = number
        min_size                = number
      })
      layout_nodes              = object({
        ami_type                = string
        desired_size            = number
        ebs                     = object({
          delete_on_termination = bool
          encrypted             = bool
          iops                  = number
          kms_key_id            = string
          snapshot_id           = string
          throughput            = number
          volume_size           = string
          volume_type           = string
        })
        instance_types          = list(string)
        max_size                = number
        min_size                = number
      })
      ranker_nodes              = object({
        ami_type                = string
        desired_size            = number
        ebs                     = object({
          delete_on_termination = bool
          encrypted             = bool
          iops                  = number
          kms_key_id            = string
          snapshot_id           = string
          throughput            = number
          volume_size           = string
          volume_type           = string
        })
        instance_types          = list(string)
        max_size                = number
        min_size                = number
      })
      summary_nodes             = object({
        ami_type                = string
        desired_size            = number
        ebs                     = object({
          delete_on_termination = bool
          encrypted             = bool
          iops                  = number
          kms_key_id            = string
          snapshot_id           = string
          throughput            = number
          volume_size           = string
          volume_type           = string
        })
        instance_types          = list(string)
        max_size                = number
        min_size                = number
      })
    })
  })
  default                       = {
    node_groups                 = {
      cpu_memory_nodes          = {
        ami_type                = "AL2023_x86_64_STANDARD"
        desired_size            = 1
        ebs                     = {
          delete_on_termination = true
          encrypted             = true
          iops                  = null
          kms_key_id            = null
          snapshot_id           = null
          throughput            = null
          volume_size           = 30
          volume_type           = "gp2"
        }
        instance_types          = ["m6a.xlarge"]
        max_size                = 4
        min_size                = 1
      }
      cpu_only_nodes            = {
        ami_type                = "AL2023_x86_64_STANDARD"
        desired_size            = 4
        ebs                     = {
          delete_on_termination = true
          encrypted             = true
          iops                  = 3000
          kms_key_id            = null
          snapshot_id           = null
          throughput            = 128
          volume_size           = 30
          volume_type           = "gp3"
        }
        instance_types          = ["t3a.medium"]
        max_size                = 15
        min_size                = 4
      }
      layout_nodes              = {
        ami_type                = "AL2023_x86_64_NVIDIA"
        desired_size            = 1
        ebs                     = {
          delete_on_termination = true
          encrypted             = true
          iops                  = null
          kms_key_id            = null
          snapshot_id           = null
          throughput            = null
          volume_size           = 75
          volume_type           = "gp2"
        }
        instance_types          = ["g4dn.xlarge"]
        max_size                = 5
        min_size                = 1
      }
      ranker_nodes              = {
        ami_type                = "AL2023_x86_64_NVIDIA"
        desired_size            = 1
        ebs                     = {
          delete_on_termination = true
          encrypted             = true
          iops                  = null
          kms_key_id            = null
          snapshot_id           = null
          throughput            = null
          volume_size           = 75
          volume_type           = "gp2"
        }
        instance_types          = ["g6e.xlarge"]
        max_size                = 10
        min_size                = 1
      }
      summary_nodes             = {
        ami_type                = "AL2023_x86_64_NVIDIA"
        desired_size            = 1
        ebs                     = {
          delete_on_termination = true
          encrypted             = true
          iops                  = null
          kms_key_id            = null
          snapshot_id           = null
          throughput            = null
          volume_size           = 100
          volume_type           = "gp2"
        }
        instance_types          = ["g6e.xlarge"]
        max_size                = 10
        min_size                = 1
      }
    }
  }
}

variable "vpc" {
  description       = "VPC settings, for creating a VPC if needed"
  type              = object({
    cidr            = string
    private_subnets = list(string)
    public_subnets  = list(string)
  })
  default           = {
    cidr            = "10.0.0.0/16"
    private_subnets = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
    public_subnets  = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  }
}

variable "app_irsa_s3_buckets" {
  description = "Optional S3 bucket names the GroundX application role may use. Not set keeps access to every bucket; an empty list grants no S3 access."
  type        = list(string)
  default     = null

  validation {
    condition = var.app_irsa_s3_buckets == null ? true : alltrue([
      for name in var.app_irsa_s3_buckets : can(regex("^[A-Za-z0-9._-]+$", name))
    ])
    error_message = "app_irsa_s3_buckets must list bucket names only, using letters, digits, dots, underscores and hyphens, for example groundx-files. Remove the setting to keep access to every bucket, or use an empty list for no S3 access."
  }
}

variable "app_irsa_sqs_queues" {
  description = "Optional SQS queue names, in this install's account and region, the GroundX application role may use. Not set keeps access to every queue; an empty list grants no SQS access."
  type        = list(string)
  default     = null

  validation {
    condition = var.app_irsa_sqs_queues == null ? true : alltrue([
      for name in var.app_irsa_sqs_queues : can(regex("^[A-Za-z0-9._-]+$", name))
    ])
    error_message = "app_irsa_sqs_queues must list queue names only, using letters, digits, dots, underscores and hyphens, for example file-process. Remove the setting to keep access to every queue, or use an empty list for no SQS access."
  }
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "Optional address ranges allowed to reach the EKS cluster's public API endpoint. Not set keeps the endpoint open to all addresses."
  type        = list(string)
  default     = null

  validation {
    condition = var.cluster_endpoint_public_access_cidrs == null ? true : (
      length(var.cluster_endpoint_public_access_cidrs) > 0 &&
      alltrue([for c in var.cluster_endpoint_public_access_cidrs : can(cidrhost(c, 0))])
    )
    error_message = "cluster_endpoint_public_access_cidrs must list at least one address range such as 203.0.113.5/32. Remove the setting to keep the endpoint open to all addresses."
  }
}
