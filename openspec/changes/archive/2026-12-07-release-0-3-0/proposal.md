# Deploy the built GroundX images

## Why

Protected image requests need their access policy and link lifetime at dispatch. Cashbot and Extraction Agents need to reuse signed links across repeated requests.

## What Changes

Deploy the native image delivery and extraction save fixes to the existing GroundX EKS applications and three Cashbot summary workers. Keep Helm at 0.2.7. Chart 0.3.0 publication was withdrawn.

Update PreProcessTrainFile before extraction workers so protected jobs receive their file-access policy and link lifetime. Use the existing image transport setting and the independently configurable image cache delivered by Cashbot PR #2014, Extraction Agents PR #248 and groundx-on-prem PR #204. Preserve queue routing, existing access policies and API availability.

Production acceptance covers the registered extraction fixtures, saved defaults, ordinary RAG and shared image URLs. Dev acceptance remains deferred. Rollback uses the prior image digests, worker binaries and configuration.
