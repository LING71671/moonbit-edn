# External EDN comparison

[简体中文](ORACLE_zh.md) | [Project](../README.md)

## Recorded result

On 2026-11-02 and again on 2027-01-01 with MoonBit 1.0 RC3,
`scripts/differential.py` passed **68 semantic comparisons** per run across
29 original valid-input fixtures and five forms produced by all three executable
examples. Each input is compared with the MoonBit reader's normalized result;
each MoonBit writer result is independently read by Python and compared again.
The examples cover a dependency map, an offline transaction and successive records.
This is a defined comparison corpus, not a complete EDN conformance result.

## Reproduce on Windows

Use an installed MoonBit toolchain with a working native backend. Create the
isolated Python environment and install the exact oracle revision and versions:

```powershell
$venv = Join-Path $env:LOCALAPPDATA 'moonbit-edn-oracle-313'
uv venv $venv --python 3.13.14
$python = Join-Path $venv 'Scripts\python.exe'
uv pip install --link-mode copy --python $python 'edn-format @ git+https://github.com/swaroopch/edn_format.git@4e33bcaf08539fde4990349ae3e9194c10bc8566' 'ply==3.11' 'pyrfc3339==2.1.1' 'pytz==2026.6'
& $python scripts\differential.py
```

The recorded runs used CPython 3.13.14. Set `$venv` to your preferred environment location. Using `--link-mode copy` keeps the environment usable after clearing the uv cache.
The distribution reports
`edn-format==0.8.0`; the script verifies its Git commit using installation
metadata, together with every dependency version. It invokes
`moon run --target native cmd/examples` and `cmd/oracle`; the bridge accepts EDN
arguments after `--edn` and emits JSON lines containing input, writer output and
typed normalization. The comparison script itself performs no installation.

## Normalization and coverage

The original fixtures cover scalars, signed 64-bit boundaries, arbitrary integers,
exact decimals, finite floats, escaped strings, named/Unicode characters,
symbols/keywords, list/vector identity, maps with non-string keys, sets, comments,
commas, discards, `#inst`, `#uuid` and a preserved `#app/point` tag. No upstream
test cases or implementation source were copied.

Normalization keeps string/character, list/vector and numeric kinds distinguishable.
Python erases the `N` suffix distinction, so both integer kinds use the same
integer comparison representation; MoonBit's category retention is tested locally.
Exact decimals use coefficient/exponent strings without floating-point conversion
or context-dependent decimal rounding. Map entries and set members are sorted by
their normalized representation. A pure handler preserves the one custom tag.

## Exclusions and limits

Invalid-input acceptance, duplicate policies and resource limits are checked by
local tests, not inferred from Python. Ratios, octal/radix numbers, metadata,
reader evaluation and other Clojure extensions are excluded. This corpus does not
compare surrogate-pair handling, all Unicode names, signed-zero representation,
mixed numeric-key collisions or unmarked integer overflow. Instant comparisons
use UTC whole-second text; alternate offsets/fractions are outside this corpus.
There is no Clojure oracle run, generated differential corpus or exhaustive
upstream suite result recorded here. The pinned
[EDN specification](https://github.com/edn-format/edn/tree/a51127aecd318096667ae0dafa25353ecb07c9c3)
defines the intended boundary; the
[Python implementation](https://github.com/swaroopch/edn_format/tree/4e33bcaf08539fde4990349ae3e9194c10bc8566)
provides comparison evidence only.
