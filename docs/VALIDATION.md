# Validation records

[简体中文](VALIDATION_zh.md) | [Project](../README.md) | [Acceptance](ACCEPTANCE.md)

## Release 0.1.0 on 2027-01-01

[GitHub Actions](https://github.com/LING71671/moonbit-edn/actions/runs/53131211099) built [commit `5f53b85`](https://github.com/LING71671/moonbit-edn/commit/5f53b85fdc568911aa29b390ddd986b7b327aaac) in fresh Ubuntu jobs. Both native and wasm-gc passed formatting, warning-free checks, builds, tests and examples. The native job also checked generated files.

All 18 files installed from [Mooncakes](https://mooncakes.io/docs/LING71671/edn) matched that commit after line-ending normalization. In an independent Windows module, we ran `moon add LING71671/edn@0.1.0`, put the README import in `moon.pkg` and its test in `example.mbt`, then ran `moon check --deny-warn` and `moon test` for native and wasm-gc. Both targets passed the round trip.

## MoonBit 1.0 RC3 on 2027-01-01

The SDK included `moon 0.1.20261218`, `moonrun 0.1.20261218` and `moonc v1.0.0-rc3+59b6157b9`. Tests ran on Windows and in a separate source directory on Debian 13 x86-64 under WSL 2. The SDK migration changed the syntax for deriving traits, the radix argument for integer parsing and the hash set insertion method. Public signatures and the EDN data model are unchanged.

| Check | Observed result |
| --- | --- |
| `moon fmt --check` and `moon info --target native,wasm-gc` | Passed on both systems. Generated interfaces matched. |
| `moon check --deny-warn` and `moon build` with each target | Passed for native and wasm-gc on both systems |
| `moon test --target native` and `moon test --target wasm-gc` | 130 passed, 0 failed per system and target |
| `moon run cmd/examples` with each target | All three scenarios succeeded on both systems and targets |
| `python scripts/generate_fixtures.py --check` | 82 generated tests matched the manifest |
| `python scripts/generate_unicode.py --check` | 658 Unicode 15.1.0 letter ranges matched the checked-in table |
| [Python comparison](ORACLE.md) on Windows | 68 semantic comparisons passed |

On Windows, the default wasm and JS targets also passed all 130 tests with RC3. A separate compatibility check with `moonc v1.0.0-rc1+3c0520448` passed the warning-free checks and all 130 tests on both native and wasm-gc.

Use Python 3.13 and the SDK's `moonfmt` for the two generation checks. To regenerate a file, run the corresponding command without `--check`. Regenerate the public interfaces with `moon info`.

## Initial implementation on 2026-11-02

Recorded on 2026-11-02 on Windows, using `moon 0.1.20261028`, `moonc v0.10.18+6c83a7f62`, and `moonrun 0.1.20261028`. No third-party MoonBit dependencies are used.

| Check | Observed result |
| --- | --- |
| `moon check --deny-warn` | Passed without warnings |
| `moon check --deny-warn --target native` | Passed without warnings |
| `moon fmt --check` | Passed |
| `moon test --target wasm-gc` | 130 passed, 0 failed |
| `moon test --target native` | 130 passed, 0 failed |
| `moon build --target native` | Passed; examples and oracle bridge built |
| `moon run cmd/examples` and `--target native` | Three scenarios executed successfully |
| `python scripts/generate_fixtures.py --check` | Verified 82 generated fixture tests |

The test count includes **82 original fixture cases** across 11 feature groups, plus reader, writer, scalar/equality/hash, tag, and scenario tests. One fixed-seed test generates **512 values** with seed `0xED020026`; each checks semantic round trip, equal hashes, and stable serialization. These are three separate counts, not 642 independent test cases.

## What the scenarios demonstrate

The dependency example prints `dependency: org.clojure/clojure 1.12.0` and valid rewritten EDN. The transaction example constructs a typed UUID and exact decimal without submitting to a database. Successive reading processes three records, preserving large integers, exact decimals, custom tags, and sets.

The original [fixture manifest](fixtures.json) is the source for `fixtures_test.mbt`. Generated tests include numeric boundaries, malformed names/escapes/containers, duplicate keys/elements, tags, trailing forms, discards, and configured limits. Typed constructor tests separately guard against erasing numeric or collection categories.

## External comparison and remaining work

The optional Python comparison is described with exact revisions, dependency versions, normalization, commands, observed results, and exclusions in [ORACLE.md](ORACLE.md). It covers a defined valid-input subset, not the entire manifest or rejection policy.

The [GitHub Actions workflow](https://github.com/LING71671/moonbit-edn/actions/workflows/ci.yml) installs the current official SDK and checks native and wasm-gc. It also verifies generated files in the native job. The workflow passed `actionlint` locally. A Clojure oracle, broader generated differential testing, performance measurements and competition registration remain open. No upstream test corpus was copied, and no full-standard certification is claimed.
