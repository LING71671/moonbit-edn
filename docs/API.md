# API and data semantics

[简体中文](API_zh.md) | [Project](../README.md) | [Fixture manifest](fixtures.json)

## Reading and writing

Import the root package `LING71671/edn` as `edn`. These functions raise `EdnError` on failure.

```moonbit
let value = @edn.read_one("{:enabled true :items [1 2]}")
let text = @edn.write(value)
let forms = @edn.read_all("nil 42 :ready")
let reader = @edn.Reader::new("1 2")
let first = reader.next() // Some(Integer(1))
```

`read_one` requires exactly one retained form; empty input and additional forms fail. Trailing comments and discarded forms are still consumed and validated. `read_all` returns an empty array for empty input. `Reader::next` reads successive forms from one supplied string and returns `None` at EOF; it does not accept incremental byte chunks. After a parse error, discard that reader.

`write` emits deterministic EDN: list/vector order is preserved, while maps and sets are sorted by serialized keys/elements. Original whitespace, comments, numeric spelling, and map/set ordering are not retained. Invalid manually constructed values and duplicate map keys/set elements fail.

## Values, numbers, and equality

`Value` exposes `Nil`, `Bool`, `Text`, `Character`, `Symbol`, `Keyword`, four numeric constructors, `List`, `Vector`, `Map`, `Set`, and `Tagged`. Keyword payloads exclude the leading colon. `Value::get(key)` returns an optional map value using structural equality.

| Numeric constructor | Representation and behavior |
| --- | --- |
| `Integer(Int64)` | Signed 64-bit integer; overflow requires an explicit `N` suffix. |
| `BigInteger(String)` | Signed decimal digits, arbitrary length subject to resource limits; written with `N`. |
| `Float(Double)` | Finite binary double; written with a decimal point or exponent. |
| `Decimal(String)` | Exact signed coefficient/exponent text, written with `M`; `123.4500M` becomes `12345e-2M`, zero becomes `0e0M`. |

Input numeric exponents and normalized decimal exponents must stay within −1,000,000 to +1,000,000. Precision is preserved for big integers and decimals; no arithmetic API is provided. Numeric categories compare separately. Decimal coefficient/exponent normalization does not preserve source scale. Binary floats can round or underflow; use `M` for exact values.

Lists and vectors compare equally when corresponding elements compare equally, while their constructors and written delimiters remain distinct. Map/set order does not affect equality or hashing. Reader and writer reject duplicates under these rules, including structurally equal collection keys. Equality/hashing assume valid, finite, acyclic values. Values contain mutable arrays: do not mutate a value, or anything nested within it, while using it as a hash key. The writer validates manually constructed values and bounds traversal.

## Tags and standard boundary

Tags remain `Tagged(name, payload)` data and never execute code. Unknown tags are preserved by default. `reject_unknown_tags: true` rejects them, including inside discarded forms; there is no handler-registration API.

`#uuid` requires an 8-4-4-4-12 hexadecimal string and compares case-insensitively. `#inst` requires a Gregorian RFC 3339 timestamp with a time-zone offset; equivalent offsets and fractional trailing zeroes compare equally without floating-point conversion. Their original payload strings remain unchanged when written. Lowercase `t`/`z` and `-00:00` are accepted. Leap seconds are accepted only at the 27 announced positive leap instants through 2016-12-31, including offset equivalents, using the [IERS table updated through Bulletin 72](https://hpiers.obspm.fr/iers/bul/bulc/Leap_Second.dat). Future announcements require a table update.

Clojure evaluation, quoting/dereferencing, reader conditionals, ratios, radix-number extensions, metadata, and namespaced-map shorthand are outside scope.

## Limits and errors

Pass an optional `ReadOptions` to any reader entry point. Defaults are `max_depth: 128`, `max_token_length: 65536`, `max_input_length: 1048576`, `max_forms: 100000`, and `reject_unknown_tags: false`. Limits must be nonnegative. String lengths and source offsets count UTF-16 code units. The form budget includes nested and discarded forms, not just returned top-level values. Collections, tags, and discards consume nesting depth.

`ParseError(message, location)` includes a zero-based UTF-16 `offset` and one-based `line`/`column`; CRLF is one line ending. `WriteError(message)` has no source location. Writer limits are fixed at 128 nested edges, 100,000 value nodes, and 8,388,608 UTF-16 output units. These are validation limits, not a streaming-memory guarantee.

The original [fixture manifest](fixtures.json) generates executable tests. Observed results are recorded in [validation](VALIDATION.md); the optional external oracle's scope and exclusions are recorded separately in [ORACLE.md](ORACLE.md).
