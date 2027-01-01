"""Compare original EDN fixtures and executable examples with a pinned oracle.

Run with the isolated interpreter documented in docs/ORACLE.md. This script
does not install packages, fetch dependencies, or claim invalid-input conformance.
"""

from __future__ import annotations

import json
import subprocess
import sys
from collections.abc import Mapping
from dataclasses import dataclass
from datetime import date, datetime
from decimal import Decimal
from importlib import metadata
from pathlib import Path
from uuid import UUID

import edn_format
from edn_format.char import Char
from edn_format.immutable_list import ImmutableList


ROOT = Path(__file__).resolve().parents[1]
ORACLE_COMMIT = "4e33bcaf08539fde4990349ae3e9194c10bc8566"
VERSIONS = {
    "edn-format": "0.8.0",
    "ply": "3.11",
    "pyrfc3339": "2.1.1",
    "pytz": "2026.6",
}

# Original project fixtures, not copied from upstream tests.
FIXTURES = [
    "nil",
    "true",
    "false",
    "0",
    "-9223372036854775808",
    "9223372036854775807",
    "9007199254740993N",
    "-123456789012345678901234567890N",
    "0.10000000000000000001M",
    "1.230000M",
    "-12e3M",
    "1.5",
    "-1.25e-3",
    '"text\\n\\t\\\"\\\\\\u03bb"',
    "\\a",
    "\\newline",
    "\\u03bb",
    "app/name",
    ":app/name",
    "()",
    "[]",
    "(1 :a [true nil])",
    "[1, #_2 3 ; comment\n4]",
    "{:a 1 :b [2 3]}",
    "{[1 2] :pair 7 app/name}",
    "#{:a :b :c}",
    "#app/point [1 2]",
    '#inst "2024-02-29T12:34:56Z"',
    '#uuid "550e8400-e29b-41d4-a716-446655440000"',
]


@dataclass(frozen=True)
class PreservedTag:
    name: str
    payload: object


def decimal_text(value: Decimal) -> str:
    """Canonical coefficient/exponent without context-dependent rounding."""
    sign, digits, exponent = value.as_tuple()
    coefficient = "".join(str(digit) for digit in digits).lstrip("0")
    if not coefficient:
        return "0e0"
    while coefficient.endswith("0"):
        coefficient = coefficient[:-1]
        exponent += 1
    return ("-" if sign else "") + coefficient + "e" + str(exponent)


def normalized(value: object) -> list:
    if value is None:
        return ["nil"]
    if isinstance(value, bool):
        return ["bool", value]
    if isinstance(value, Char):
        return ["char", str(value)]
    if isinstance(value, edn_format.Keyword):
        return ["keyword", value.name]
    if isinstance(value, edn_format.Symbol):
        return ["symbol", value.name]
    if isinstance(value, str):
        return ["string", value]
    if isinstance(value, int):
        return ["integer", str(value)]
    if isinstance(value, Decimal):
        return ["decimal", decimal_text(value)]
    if isinstance(value, float):
        return ["float", value]
    if isinstance(value, PreservedTag):
        return ["tag", value.name, normalized(value.payload)]
    if isinstance(value, UUID):
        return ["tag", "uuid", ["string", str(value)]]
    if isinstance(value, datetime):
        text = value.isoformat().replace("+00:00", "Z")
        return ["tag", "inst", ["string", text]]
    if isinstance(value, date):
        raise TypeError("date-only #inst is outside this comparison corpus")
    if isinstance(value, ImmutableList):
        return ["vector", [normalized(item) for item in value]]
    if isinstance(value, tuple):
        return ["list", [normalized(item) for item in value]]
    if isinstance(value, Mapping):
        return ["map", [[normalized(key), normalized(item)] for key, item in value.items()]]
    if isinstance(value, (set, frozenset)):
        return ["set", [normalized(item) for item in value]]
    raise TypeError(f"unhandled oracle value: {type(value).__name__}")


def canonical(value: list) -> list:
    kind = value[0]
    if kind in {"list", "vector", "set"}:
        members = [canonical(item) for item in value[1]]
        if kind == "set":
            members.sort(key=json.dumps)
        return [kind, members]
    if kind == "map":
        pairs = [[canonical(key), canonical(item)] for key, item in value[1]]
        pairs.sort(key=json.dumps)
        return [kind, pairs]
    if kind == "tag":
        return [kind, value[1], canonical(value[2])]
    return value


def run_moon(package: str, *arguments: str) -> str:
    result = subprocess.run(
        ["moon", "run", "--target", "native", package, "--", *arguments],
        cwd=ROOT,
        text=True,
        encoding="utf-8",
        capture_output=True,
        check=True,
    )
    return result.stdout


def check_installation() -> None:
    for package, expected in VERSIONS.items():
        actual = metadata.version(package)
        if actual != expected:
            raise RuntimeError(f"{package}: expected {expected}, found {actual}")
    direct_url = json.loads(metadata.distribution("edn-format").read_text("direct_url.json") or "{}")
    if direct_url.get("vcs_info", {}).get("commit_id") != ORACLE_COMMIT:
        raise RuntimeError("edn-format must be installed from the documented exact Git commit")


def main() -> None:
    check_installation()
    edn_format.add_tag("app/point", lambda payload: PreservedTag("app/point", payload))
    # These five forms come from all three executable demonstrations: deps,
    # transaction, and successive records. This also checks actual writer output.
    prefixes = ("deps: ", "transaction: ", "record: ")
    examples = [
        line.removeprefix(prefix)
        for line in run_moon("cmd/examples").splitlines()
        for prefix in prefixes
        if line.startswith(prefix)
    ]
    if len(examples) != 5:
        raise RuntimeError(f"expected five forms from three examples, found {len(examples)}")
    inputs = FIXTURES + examples
    records = [json.loads(line) for line in run_moon("cmd/oracle", "--edn", *inputs).splitlines()]
    if len(records) != len(inputs):
        raise RuntimeError("MoonBit bridge did not return one record per supplied form")
    for index, (source, record) in enumerate(zip(inputs, records, strict=True), start=1):
        if record["input"] != source:
            raise AssertionError(f"fixture {index}: bridge input mismatch")
        expected = canonical(normalized(edn_format.loads(source)))
        actual = canonical(record["normalized"])
        rewritten = canonical(normalized(edn_format.loads(record["output"])))
        if actual != expected or rewritten != expected:
            raise AssertionError(
                f"fixture {index}: {source!r}\n"
                f"oracle={expected!r}\nmoon={actual!r}\nrewritten={rewritten!r}"
            )
    print(f"PASS: {len(FIXTURES)} original fixtures + {len(examples)} forms from 3 examples")
    print(f"PASS: {len(inputs) * 2} semantic comparisons (reader and externally reread writer output)")
    print(f"Oracle: edn-format {VERSIONS['edn-format']} @ {ORACLE_COMMIT}")
    print("Dependencies: " + ", ".join(f"{name}=={version}" for name, version in VERSIONS.items()))


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        sys.stderr.write(error.stdout or "")
        sys.stderr.write(error.stderr or "")
        raise
