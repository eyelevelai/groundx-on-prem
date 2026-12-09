## Why

A direct Terraform install and the interactive installer should request the same EKS version when no override is supplied.

## What Changes

Set 1.35 in the existing Terraform variable. Generate a version override only when preserving a running cluster. Direct Terraform users with an unpinned cluster on another version must set its running version before planning.
