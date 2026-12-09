# layout-ocr-table-recovery Specification

## Purpose
Lets operators turn on the layout service's Tesseract table recovery pass through the chart. It is off by default.
## Requirements
### Requirement: `layout.ocr.tableRecoveryEnabled` turns Tesseract table recovery on or off

The chart SHALL expose a boolean `layout.ocr.tableRecoveryEnabled`, default `false`, rendered identically by `src/groundx` and the `helm/` mirror into the layout `config.py` Secret as the Python boolean `ocrTableRecoveryEnabled=False` or `ocrTableRecoveryEnabled=True`. A non-boolean value SHALL fail schema validation before any resource renders.

#### Scenario: Unset renders off

- **GIVEN** `layout.ocr.tableRecoveryEnabled` is not set
- **WHEN** the chart renders the layout `config.py` Secret
- **THEN** `config.py` contains `ocrTableRecoveryEnabled=False,`
- **AND** no other line of `config.py` changes

#### Scenario: True renders on

- **GIVEN** `layout.ocr.tableRecoveryEnabled: true`
- **WHEN** the chart renders the layout `config.py` Secret
- **THEN** `config.py` contains `ocrTableRecoveryEnabled=True,`, which loads as the Python boolean `True`

#### Scenario: A non-boolean value is rejected

- **GIVEN** `layout.ocr.tableRecoveryEnabled` is the string `"yes"`
- **WHEN** Helm validates the values against `values.schema.json`
- **THEN** validation fails on `layout/ocr/tableRecoveryEnabled` and no resource renders

