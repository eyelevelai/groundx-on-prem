#!/usr/bin/env python3
"""Verify the bundled Percona seed values run Percona in MASTER strict mode."""

from __future__ import annotations

import configparser
import json
import subprocess
import sys
import typing
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
SEED_FILES = (
    Path("src/groundx/values/percona/values.cluster.yaml"),
    Path("helm/values/percona/values.cluster.yaml"),
)
STRICT_MODE_OPTION = "pxc_strict_mode"
STRICT_MODE_SECTION = "mysqld"
STRICT_MODE_VALUE = "MASTER"


class SeedCheckError(Exception):
    pass


class _RepeatedKey(Exception):
    def __init__(self, key: str) -> None:
        super().__init__(key)
        self.key = key


def _reject_repeated_keys(pairs: typing.List[typing.Tuple[str, typing.Any]]) -> typing.Dict[str, typing.Any]:
    mapping: typing.Dict[str, typing.Any] = {}
    for key, value in pairs:
        if key in mapping:
            raise _RepeatedKey(key)
        mapping[key] = value
    return mapping


LOOSE_PREFIX = "loose_"


def _option_name(name: str) -> str:
    option = name.strip().lower().replace("-", "_")
    if option.startswith(LOOSE_PREFIX):
        return option[len(LOOSE_PREFIX):]
    return option


def _read_yaml(path: Path, yq: str) -> typing.Any:
    if not path.exists():
        raise SeedCheckError(f"{path}: file not found")
    if not path.is_file():
        raise SeedCheckError(f"{path}: not a regular file")
    try:
        content = path.read_bytes()
    except OSError as exc:
        raise SeedCheckError(f"{path}: cannot read file: {exc}") from exc

    try:
        result = subprocess.run(
            [yq, "-p=yaml", "-o=json", ".", "-"],
            input=content,
            capture_output=True,
            check=False,
        )
    except FileNotFoundError as exc:
        raise SeedCheckError(f"{path}: yq not found at {yq!r}; it is needed to read YAML") from exc
    except OSError as exc:
        raise SeedCheckError(f"{path}: cannot run yq at {yq!r}: {exc}") from exc

    if result.returncode != 0:
        detail = result.stderr.decode("utf-8", errors="replace").strip()
        raise SeedCheckError(f"{path}: not valid YAML: {detail}")

    try:
        return json.loads(result.stdout.decode("utf-8"), object_pairs_hook=_reject_repeated_keys)
    except _RepeatedKey as exc:
        raise SeedCheckError(f"{path}: a YAML mapping repeats the key {exc.key!r}") from exc
    except (UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise SeedCheckError(f"{path}: yq did not return one JSON document: {exc}") from exc


def _parse_options(path: Path, text: str) -> configparser.ConfigParser:
    for number, line in enumerate(text.splitlines(), start=1):
        if not line.strip():
            continue
        if line[0].isspace():
            raise SeedCheckError(f"{path}: pxc.configuration line {number} starts with whitespace")
        if line.startswith("!"):
            raise SeedCheckError(
                f"{path}: pxc.configuration line {number} is an include directive, which this check cannot follow"
            )

    parser = configparser.ConfigParser(
        delimiters=("=",),
        comment_prefixes=("#", ";"),
        inline_comment_prefixes=None,
        allow_no_value=True,
        interpolation=None,
        strict=True,
    )
    parser.optionxform = _option_name
    try:
        parser.read_string(text, source=str(path))
    except configparser.DuplicateOptionError as exc:
        if exc.option == STRICT_MODE_OPTION:
            raise SeedCheckError(f"{path}: {STRICT_MODE_OPTION} is set more than once") from exc
        raise SeedCheckError(f"{path}: pxc.configuration cannot be parsed: {exc}") from exc
    except configparser.Error as exc:
        raise SeedCheckError(f"{path}: pxc.configuration cannot be parsed: {exc}") from exc

    if parser.defaults():
        raise SeedCheckError(
            f"{path}: pxc.configuration sets options in a [{parser.default_section}] group, which this check does not read"
        )
    return parser


def check_seed(path: Path, yq: str = "yq") -> None:
    path = Path(path)
    document = _read_yaml(path, yq)
    if not isinstance(document, dict):
        raise SeedCheckError(f"{path}: the YAML document is not a mapping")

    if "pxc" not in document:
        raise SeedCheckError(f"{path}: pxc.configuration is missing")
    pxc = document["pxc"]
    if not isinstance(pxc, dict):
        raise SeedCheckError(f"{path}: pxc is not a mapping")
    if "configuration" not in pxc or pxc["configuration"] is None:
        raise SeedCheckError(f"{path}: pxc.configuration is missing")
    configuration = pxc["configuration"]
    if not isinstance(configuration, str):
        raise SeedCheckError(f"{path}: pxc.configuration is not a string")
    if not configuration.strip():
        raise SeedCheckError(f"{path}: pxc.configuration is empty")

    parser = _parse_options(path, configuration)
    sections = [section for section in parser.sections() if parser.has_option(section, STRICT_MODE_OPTION)]
    if not sections:
        raise SeedCheckError(f"{path}: pxc.configuration does not set {STRICT_MODE_OPTION}")
    if len(sections) > 1:
        raise SeedCheckError(f"{path}: {STRICT_MODE_OPTION} is set more than once ({', '.join(sections)})")
    if sections[0] != STRICT_MODE_SECTION:
        raise SeedCheckError(
            f"{path}: {STRICT_MODE_OPTION} is not in [{STRICT_MODE_SECTION}] (found in [{sections[0]}])"
        )

    value = parser.get(STRICT_MODE_SECTION, STRICT_MODE_OPTION)
    if value != STRICT_MODE_VALUE:
        raise SeedCheckError(f"{path}: {STRICT_MODE_OPTION} is {value!r}, expected {STRICT_MODE_VALUE}")


def main(argv: typing.Sequence[str]) -> int:
    paths = [Path(item) for item in argv] if argv else [ROOT / item for item in SEED_FILES]
    failed = False
    for path in paths:
        try:
            check_seed(path)
        except SeedCheckError as exc:
            print(f"verify-percona-seed-values: {exc}", file=sys.stderr)
            failed = True
        else:
            print(f"verify-percona-seed-values: {path} sets {STRICT_MODE_OPTION}={STRICT_MODE_VALUE} in [{STRICT_MODE_SECTION}]")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
