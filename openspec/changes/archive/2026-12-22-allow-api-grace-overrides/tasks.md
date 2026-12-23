## Checks
- [x] Reproduce schema rejection and verify distinct API overrides.
- [x] Verify defaults, timeout changes, zero and invalid input, and the full Helm gate.
- [x] Check both chart surfaces and the production dry run.

Both chart surfaces passed checks for the five API defaults, timeout changes, independent overrides, explicit zero and invalid values. All 624 tests passed. Server dry runs matched Helm revision 430 with the protected values. Setting only ranker.api.replicas.gracePeriod to 185 changed only that Deployment's shutdown deadline.
