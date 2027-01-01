# MoonBit EDN

[简体中文](https://github.com/LING71671/moonbit-edn/blob/main/README_zh.md) | [Research](https://github.com/LING71671/moonbit-edn/blob/main/docs/RESEARCH.md) | [Acceptance](https://github.com/LING71671/moonbit-edn/blob/main/docs/ACCEPTANCE.md)

Pure MoonBit reader and writer for standard Extensible Data Notation, preserving its typed data model across read/write round trips.

## Install and use

Add [`LING71671/edn`](https://mooncakes.io/docs/LING71671/edn) to your MoonBit module.

```sh
moon add LING71671/edn@0.1.0
```

Add the package to the `import` block in your `moon.pkg`.

```moonbit
import {
  "LING71671/edn",
}
```

This test reads and writes a record with an exact decimal and a set.

```moonbit
test "EDN round trip" {
  let value = @edn.read_one("{:amount 0.10000000000000000001M :ids #{1 2}}")
  let text = @edn.write(value)
  assert_true(@edn.read_one(text) == value)
}
```

`read_one` requires exactly one form. `read_all` returns all forms. Use `Reader::new(input)` and `Reader::next()` to read successive forms. See [API and data policies](https://github.com/LING71671/moonbit-edn/blob/main/docs/API.md) for errors, limits, equality, and the exact numeric representation.

## Build from source

The [MoonBit SDK](https://www.moonbitlang.com/download/) used for the latest checks was 1.0 RC3 (`moon 0.1.20261218`, `moonc v1.0.0-rc3+59b6157b9`). If you have multiple SDKs installed, check which one is active with `moon version --all`.

```sh
moon fmt --check
moon check --deny-warn
moon build
moon test --target wasm-gc
moon test --target native
moon run cmd/examples
```

The library and MoonBit tests require only the SDK. See [validation](https://github.com/LING71671/moonbit-edn/blob/main/docs/VALIDATION.md) for backend results and optional Python checks.

## Problem and ecosystem value

EDN carries keywords, symbols, sets, non-string map keys and tagged values that cannot be represented faithfully by a plain JSON conversion. A MoonBit tool working with Clojure project files or EDN datasets should read and write these values directly.

This is an established format with [a public specification](https://github.com/edn-format/edn). Clojure CLI and tools.deps use [deps.edn](https://clojure.org/reference/deps_edn); Datomic documents [EDN transactions, queries and data](https://docs.datomic.com/reference/edn.html). Python's [edn_format](https://github.com/swaroopch/edn_format) is an existing Apache-2.0 reader/writer with a test suite.

Other MoonBit packages include [`jqlssg/moonedn`](https://mooncakes.io/docs/jqlssg/moonedn), which also supports EDN reading and writing, and [`tiye/cirru-edn`](https://github.com/Cirru/cirru-edn.mbt), which uses Cirru syntax.

## Three executable use cases

| User task | Input | Library processing | Output and observable result |
| --- | --- | --- | --- |
| Inspect a Clojure project's dependencies | A `deps.edn` document with namespaced symbols, keywords, maps and vectors | Read typed EDN values and traverse the `:deps`/`:aliases` maps | A dependency summary or a valid rewritten EDN document; no Clojure/JVM runtime needed for parsing |
| Generate an offline database transaction | MoonBit values describing EDN transaction maps with keyword attributes, integers, UUID/instant or custom tags | Construct typed values, write EDN and read it back | A valid transaction data file retaining its non-JSON types; submitting it to Datomic is outside scope |
| Exchange a sequence of rich data records | Consecutive EDN forms containing sets, vector/list distinctions, exact decimals and custom tags | Read successive forms, process selected fields and write them again | A semantically equivalent EDN value sequence with precision and type identity preserved; source formatting need not be retained |

Run all three with `moon run cmd/examples`. Local execution prints the dependency summary, verifies transaction/record round trips, and processes three records. The program does not resolve dependencies or submit transactions to a database.

## Data model and scope

The reader supports EDN scalars, strings/characters and escaping, namespaced symbols/keywords, 64-bit integers, `N` arbitrary-precision integers, finite doubles and `M` exact decimals, lists, vectors, maps, sets, comments, comma whitespace, discard forms and tagged elements. `#inst` and `#uuid` payloads are validated. Unknown tags are retained or rejected by caller policy, including inside discards; no tag executes code.

`read_one`, successive-form reading, `read_all`, and `write` are implemented. Parse errors carry UTF-16 source offsets and one-based line/column positions. Default limits are 128 nesting levels, 65,536 token units, 1,048,576 input units, and 100,000 forms including nested/discarded values. Decimal exponents are bounded to ±1,000,000. Writer budgets are separate; larger output may require adjusted reader limits.

The public model preserves numeric and collection categories. Lists/vectors compare as sequences while retaining their constructors; map/set order is irrelevant to equality and hashing. Duplicate keys/elements are rejected. Big integers and exact decimals use lossless normalized decimal text, without an arithmetic API. Do not mutate arrays nested in values used as hash keys.

The reader does not evaluate Clojure or support reader conditionals, quoting, dereferencing, ratios, radix extensions or namespaced-map shorthand. It reads successive forms from one string and does not accept partial UTF-8 chunks. Source formatting, dependency resolution and database access are outside the library’s scope.

## Architecture

| Layer | Responsibility |
| --- | --- |
| Value model | Typed scalar/collection/tag values, precise numbers, equality and hashing |
| Lexer and source cursor | Token boundaries, escapes and error spans |
| Reader | Recursive collections, discard handling, successive forms and limits |
| Tag policy | Standard tag validation and caller-controlled unknown-tag handling |
| Writer and examples | Valid deterministic EDN serialization and the three complete demonstrations |

## Licensing and current state

Implementation license: [Apache-2.0](https://github.com/LING71671/moonbit-edn/blob/main/LICENSE). Tests are original project fixtures; no upstream implementation or test corpus has been copied. Python `edn_format` and Clojure remain external references under their own licenses. Unicode symbol letters use a generated Unicode 15.1 table; known positive leap seconds require maintenance when new announcements occur.

See [Acceptance](https://github.com/LING71671/moonbit-edn/blob/main/docs/ACCEPTANCE.md) for unfinished deliverables and [evidence/recheck.json](https://github.com/LING71671/moonbit-edn/blob/main/evidence/recheck.json) for the search record.
