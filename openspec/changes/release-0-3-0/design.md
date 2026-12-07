# Release sequence

1. Bind clean pushed source revisions and verify existing CI. Build the Go base first, then dependent Go images; independently build extraction, AI-service and workspace images.
2. Verify both image architectures and record digests. Bump only source and published-mirror chart version/appVersion to 0.3.0. Run the existing chart gate, preserving snapshots and assertions.
3. Publish immutable release artifacts and verify registry downloads against local package hashes. Preserve the existing Helm index and older packages.
4. Record the current dev deployment, update only affected application runtimes, and verify source/build identity across ingest, layout, summary, extraction, callback, save and search before testing.
5. Run all five configured extraction cases with unchanged PDFs, authored workflows, expected answers and scorer. Verify configured accuracy and relationships, supplied lists, missing defaults at save, and normal RAG retrieval. Capture permitted boundaries, inspect the first failing boundary, and monitor Lambda errors, extraction/summary health, queues, Redis and database connections.
6. Remove owned test resources and raw captures after scoring. Preserve bounded release, accuracy and cleanup receipts. Archive after release and accepted dev evidence; do not promote or replace reviewed fixture packs.

No infrastructure, access policy, matching, QA, validation, retry or default algorithm changes are included. Existing dev extraction is available. The chart is not installed in a new on-prem environment.
