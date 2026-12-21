## 1. Chart
- [x] 1.1 Add the values, schema and conditional Go config rendering to both chart copies.
- [x] 1.2 Document requirements for private file servers and signed URLs.
- [ ] 1.3 Verify the gateway-disabled case, render both copies, run the upload parser and pass the Helm gate.

## 2. Release
- [ ] 2.1 Pair the chart with the compatible Cashbot upload image. Stage a private origin, verify acceptance and denial, then upgrade only approved clusters. Roll back to the prior Helm revision on failure.
