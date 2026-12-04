# Design

Target the `0.3.0` release branch.

## Existing mechanism reused

Follow the `layout.ocr.timeout` pattern exactly (archived change `2026-09-25-gx-6-expose-ai-server-ocr-timeout-ocrtimeout-in-the-helm-chart`):

- A `groundx.layout.ocr.tableRecoveryEnabled` helper in `templates/_helpers/app/layout-ocr.tpl` with the same `dig` shape, default `false`.
- One line in the `env` dict of `templates/resources/layout-config-py.yaml`, kept in key order between `ocrProject` and `ocrTimeout`. It renders a Python boolean the way the same file already renders `uploadSSL`: compare the helper output with `"true"` and write `True`, otherwise `False`.
- `"tableRecoveryEnabled": { "type": "boolean" }` under `layout.ocr` in `values.schema.json`, in key order before `threads` and `timeout`.
- A commented one-line example under `layout.ocr` in `values.yaml`, under the `# timeout:` line.

The same files are copied unchanged into `helm/`. No new helper style, template or config file.

## Rollout

Upgrading changes the layout `config.py` Secret content, so the `config-hash` annotation changes and the layout API, inference and Celery worker pods restart once, as with GX-6. The default is off, so OCR behavior does not change. An operator turns the pass on with `layout.ocr.tableRecoveryEnabled: true`; that upgrade restarts the layout pods once more. The setting only has an effect with a layout image that reads `ocrTableRecoveryEnabled` and with Tesseract OCR; it is ignored when `layout.ocr.type` is `google`.

## Tests

Add two helm-unittest cases beside the `layout.ocr.timeout` cases in `tests/resources_test.yaml`: `true` renders `ocrTableRecoveryEnabled=True,`, and a string value fails schema validation. The default `False` line is covered by the existing snapshots. Snapshots are regenerated on a scratch copy and only the new line and the changed `config-hash` values are applied to the committed files, as in GX-6.
