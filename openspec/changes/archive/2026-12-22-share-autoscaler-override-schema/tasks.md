## Verification
- [x] Show the current schema rejects valid service overrides.
- [x] Apply the common definition to both chart surfaces and update the operator guide.
- [x] Verify all targets, service isolation, validation failures and the Helm gate.
- [x] Compare the production configuration, objects and hooks.

The previous schema rejected 26 services. Source and mirror passed a distinct interval for every target, a two-service override and a cluster-only render. Both policy periods matched stabilization. Invalid types, values outside 1 to 1800 seconds and fixed-service overrides were rejected. The full Helm gate passed with 624 tests. A production server dry run matched revision 430 across 60 resources, both hooks and the release values.
