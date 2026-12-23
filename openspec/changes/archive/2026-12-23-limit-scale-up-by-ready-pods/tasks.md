## 1. Limit pending pods

- [x] 1.1 Extend the existing regression checks and reproduce the unconstrained scale-up.
- [x] 1.2 Render HPA_SCALE_UP on the Metrics Deployment for enabled services. Resolve the step from the first positive replica setting in min, desired, 1 order. Pass the HPA target with it.
- [x] 1.3 Render all 28 HPA services on both chart surfaces and verify the production configuration.
