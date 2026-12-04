# Expose Tesseract table recovery as a layout OCR setting

## Why

The layout service can re-read ruled tables that self-hosted Tesseract left empty on scanned pages. This recovers table text, but those pages take longer. The maintainer decided the pass must be an operator setting, off by default, exposed like the other layout OCR settings.

## What Changes

- Add `layout.ocr.tableRecoveryEnabled` (boolean, default `false`) to both chart surfaces (`src/groundx` and the `helm/` mirror).
- Render it into the layout `config.py` Secret as `ocrTableRecoveryEnabled=False` or `ocrTableRecoveryEnabled=True`, the Python booleans the layout service reads.
- The schema rejects a non-boolean value at install time.
- Document it with a one-line comment in `values.yaml` under `layout.ocr`, like `layout.ocr.timeout`.

## Impact

- Blast radius: every install that upgrades to this chart. The layout `config.py` Secret gains one line, so its `config-hash` changes and the layout API, inference and Celery worker pods restart once. No other workload changes.
- Behavior: the default is off, so OCR output does not change. Layout images without table recovery never read the key.
- Environments: all on-prem installs on the `0.3.0` release line. No stateful resource, data or secret changes.
- Rollback: set the value back to `false` (or remove it) and upgrade, or roll back the chart. Each restarts the layout pods once.

Open design questions: none.
