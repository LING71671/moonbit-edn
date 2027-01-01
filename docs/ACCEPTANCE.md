# Acceptance checklist

[简体中文](ACCEPTANCE_zh.md) | [Project](../README.md)

Checked items have local implementation/test evidence recorded in [validation](VALIDATION.md). Unchecked items remain unfinished; local results do not imply complete standard conformance, CI success, publication, or competition acceptance.

## Types and precise values

- [x] Define public nil/bool/string/character/symbol/keyword/integer/big-integer/double/exact-decimal/list/vector/map/set/tag values. Preserve categories on read/write; `9007199254740993N` and `0.10000000000000000001M` must not pass through binary floating point.
- [x] Specify structural equality/hashing, numeric categories, collection-key behavior and duplicate key/element handling. Cover maps keyed by vectors or other supported EDN values; document any equality difference from Clojure rather than claiming runtime compatibility.
- [x] Implement spec-valid escaping, UTF-8 text boundaries, namespaced symbols/keywords, nesting, comma whitespace, comments and nested/chained `#_` discards with source-located errors.
- [x] Implement single-value and successive-form reads from supplied text, deterministic writing, and value round trips. State how trailing forms, EOF and empty input behave.
- [x] Validate `#inst` and `#uuid`; demonstrate preserved custom tags and opt-in rejection of unknown tags. Invalid standard-tag payloads must fail; no tag or `#=` form executes code.

## Standards-only conformance evidence

- [x] Create a fixture manifest mapping every built-in EDN feature to valid/invalid cases and expected typed values. Add number boundaries, illegal leading zeros, invalid names, escapes, odd maps, duplicates, truncated containers, invalid tags and limit violations.
- [ ] Pin the [EDN specification](https://github.com/edn-format/edn/tree/a51127aecd318096667ae0dafa25353ecb07c9c3), [Python edn_format](https://github.com/swaroopch/edn_format/tree/4e33bcaf08539fde4990349ae3e9194c10bc8566) and the chosen Clojure version. Record exact oracle commands and normalized typed result format.
- [ ] Curate applicable cases from Python [tests.py](https://github.com/swaroopch/edn_format/blob/4e33bcaf08539fde4990349ae3e9194c10bc8566/tests.py) with Apache-2.0 provenance. Explicitly exclude ratios, radix extensions, metadata and permissive naming behavior conflicting with the selected standard; record oracle disagreements rather than voting between implementations.
- [ ] Use Clojure's [EDN round-trip properties](https://github.com/clojure/clojure/blob/33fb064dee4cf8decdae71ed93f1a6262f7a4c28/test/clojure/test_clojure/edn.clj) as an external reference or retain applicable EPL-1.0 terms for copied material. Generate standard-only values and compare typed semantics, not printed map/set order.
- [x] Add fixed-seed generated round trips, malformed-input tests and limits preventing unbounded recursion/token allocation. Report the actual supported matrix; no blanket “100% standard tests” statement without a defined denominator.

## Complete examples and interoperability

- [x] Read an official-style `deps.edn`, produce the documented dependency summary, write valid EDN back, and confirm the rewritten value can be read by an external standard reader. No dependency resolution is required.
- [x] Construct an offline Datomic-style transaction fixture with keyword attributes and typed values, write it, read it back and compare. Do not claim actual database submission or transaction success.
- [x] Read multiple records containing list/vector, non-string keys, sets, large integers, exact decimals and custom tags; process and write them while preserving the documented data model.

## Delivery

- [ ] Run `moon check`, `moon test`, format checks and native/wasm-gc tests in CI. Record clean setup and the exact commands needed for optional external differential tests.
- [ ] Provide API/error docs, strict-standard boundary, equality/tag policies, limits, upstream attribution and known limitations; publish a participant-owned Mooncakes package.
- [ ] Record all fixture/oracle versions and show observed results in a report. Current initiation documents must not be replaced with invented results.
