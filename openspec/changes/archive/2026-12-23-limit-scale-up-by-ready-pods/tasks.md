## 1. Limit pending pods

- [x] 1.1 Extend the existing regression checks and reproduce the unconstrained scale-up.
- [x] 1.2 Render each enabled service’s step and target under `metrics.scaleUp` in the shared `config.yaml`. Resolve the step from the first positive replica setting in min, desired, 1 order.
- [x] 1.3 Render all 28 HPA services on both chart surfaces and verify the production configuration.
