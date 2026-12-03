from __future__ import annotations

import importlib.util
import tempfile
from pathlib import Path


def load_guard():
    path = Path(__file__).resolve().parents[1] / "bin" / "verify-percona-seed-values.py"
    spec = importlib.util.spec_from_file_location("verify_percona_seed_values", path)
    assert spec is not None
    module = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(module)
    return module


ACCEPTED_SEED = """\
nameOverride: db-cluster
haproxy:
  enabled: true
  size: 1
pxc:
  configuration: |
    [mysqld]
    ; options for the bundled install
    wsrep_debug=CLIENT
    wsrep_provider_options="gcache.size=1G; gcache.recover=yes"
    pxc_strict_mode=MASTER

    [sst]
    xbstream-opts=--decompress
  size: 1
secrets:
  passwords:
    root: password
"""

REJECTED_SEEDS = {
    "master only in a yaml comment and haproxy.configuration": (
        """\
# pxc_strict_mode=MASTER
haproxy:
  configuration: |
    pxc_strict_mode=MASTER
pxc:
  size: 1
""",
        "pxc.configuration is missing",
    ),
    "second strict-mode spelling overrides master": (
        """\
pxc:
  configuration: |
    [mysqld]
    pxc_strict_mode=MASTER
    pxc-strict-mode=ENFORCING
""",
        "pxc_strict_mode is set more than once",
    ),
    "loose-prefixed strict mode overrides master": (
        """\
pxc:
  configuration: |
    [mysqld]
    pxc_strict_mode=MASTER
    loose-pxc-strict-mode=ENFORCING
""",
        "pxc_strict_mode is set more than once",
    ),
    "loose_-prefixed strict mode overrides master": (
        """\
pxc:
  configuration: |
    [mysqld]
    pxc_strict_mode=MASTER
    loose_pxc_strict_mode=ENFORCING
""",
        "pxc_strict_mode is set more than once",
    ),
    "enforcing value": (
        """\
pxc:
  configuration: |
    [mysqld]
    pxc_strict_mode=ENFORCING
""",
        "expected MASTER",
    ),
    "master only under sst": (
        """\
pxc:
  configuration: |
    [mysqld]
    wsrep_debug=CLIENT
    [sst]
    pxc_strict_mode=MASTER
""",
        "pxc_strict_mode is not in [mysqld]",
    ),
    "indented option line": (
        """\
pxc:
  configuration: |
    [mysqld]
    wsrep_debug=CLIENT
      pxc_strict_mode=MASTER
""",
        "starts with whitespace",
    ),
    "include directive the check cannot follow": (
        """\
pxc:
  configuration: |
    [mysqld]
    pxc_strict_mode=MASTER
    !includedir /etc/mysql/extra.d
""",
        "include directive",
    ),
    "repeated pxc key": (
        """\
pxc:
  configuration: |
    [mysqld]
    pxc_strict_mode=MASTER
pxc:
  size: 3
""",
        "repeats the key",
    ),
    "invalid yaml": ("pxc: [\n", "not valid YAML"),
    "empty file": ("", "not a mapping"),
    "configuration is a number": ("pxc:\n  configuration: 5\n", "pxc.configuration is not a string"),
    "configuration is empty": ('pxc:\n  configuration: ""\n', "pxc.configuration is empty"),
}


def write_seed(directory: Path, name: str, text: str) -> Path:
    path = directory / name
    path.write_text(text, encoding="utf-8")
    return path


def expect_rejected(guard, path: Path, needle: str, yq: str = "yq") -> None:
    try:
        guard.check_seed(path, yq=yq)
    except guard.SeedCheckError as exc:
        message = str(exc)
        assert str(path) in message, f"failure does not name the file: {message}"
        assert needle in message, f"expected {needle!r} in {message!r}"
    else:
        raise AssertionError(f"expected SeedCheckError ({needle}) for {path.name}")


def test_real_configuration_with_other_options_passes():
    guard = load_guard()
    with tempfile.TemporaryDirectory() as directory:
        guard.check_seed(write_seed(Path(directory), "accepted.yaml", ACCEPTED_SEED))


def test_each_malformed_seed_is_rejected():
    guard = load_guard()
    with tempfile.TemporaryDirectory() as directory:
        for index, (name, (text, needle)) in enumerate(REJECTED_SEEDS.items()):
            path = write_seed(Path(directory), f"rejected-{index}.yaml", text)
            try:
                expect_rejected(guard, path, needle)
            except AssertionError as exc:
                raise AssertionError(f"{name}: {exc}") from exc


def test_missing_file_is_rejected():
    guard = load_guard()
    with tempfile.TemporaryDirectory() as directory:
        expect_rejected(guard, Path(directory) / "absent.yaml", "file not found")


def test_missing_yq_fails_closed():
    guard = load_guard()
    with tempfile.TemporaryDirectory() as directory:
        path = write_seed(Path(directory), "accepted.yaml", ACCEPTED_SEED)
        expect_rejected(guard, path, "yq not found", yq=str(Path(directory) / "no-such-yq"))


def test_main_exit_code_follows_every_file():
    guard = load_guard()
    with tempfile.TemporaryDirectory() as directory:
        good = write_seed(Path(directory), "good.yaml", ACCEPTED_SEED)
        bad_text, _ = REJECTED_SEEDS["enforcing value"]
        bad = write_seed(Path(directory), "bad.yaml", bad_text)
        assert guard.main([str(good)]) == 0
        assert guard.main([str(good), str(bad)]) == 1
        assert guard.main([str(bad), str(good)]) == 1


def test_default_files_are_both_seed_copies():
    guard = load_guard()
    assert tuple(str(item) for item in guard.SEED_FILES) == (
        "src/groundx/values/percona/values.cluster.yaml",
        "helm/values/percona/values.cluster.yaml",
    )


def main() -> int:
    test_real_configuration_with_other_options_passes()
    test_each_malformed_seed_is_rejected()
    test_missing_file_is_rejected()
    test_missing_yq_fails_closed()
    test_main_exit_code_follows_every_file()
    test_default_files_are_both_seed_copies()
    print("verify-percona-seed-values tests passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
