# Duplication and value recheck

[简体中文](RESEARCH_zh.md) | [Project](../README.md)

On 2027-01-01, the pre-release check with `moon search edn` found [`jqlssg/moonedn@0.1.8`](https://mooncakes.io/docs/jqlssg/moonedn), which reads and writes EDN. The findings below describe the original search on 2026-11-01.

Checked on **2026-11-01, Asia/Shanghai**. Result: **no standard EDN reader/writer located in the recorded public search scope**. This is not a universal absence guarantee.

## Recorded searches

The [Mooncakes metadata endpoint](https://mooncakes.io/api/v0/modules) returned **3,518 records** in the refreshed snapshot. Searches across name, description and keywords for EDN, Clojure and Cirru identified `tiye/cirru-edn` and `tiye/cirru-parser`. A loose substring regex also matched an unrelated optimization package; it was inspected as a false positive rather than counted as EDN support.

GitHub repository searches `edn moonbit` and `EDN language:MoonBit` returned the Cirru implementation and three related forks/mirrors. `clojure moonbit` returned no repositories. Code searches `"parse_edn" language:MoonBit`, `"read_edn" language:MoonBit`, and `"EDN reader" language:MoonBit` returned zero. A broad `"edn" extension:mbt` query returned 1,596 results, heavily including Cirru files and unrelated substrings in Office/data/other sources. Its top results were reviewed; it was not exhaustively paginated and must not be reported as 1,596 examined files. An attempted code query using `in:name` failed with HTTP 422 and was not absence evidence. Web searches for standard EDN + MoonBit did not identify another implementation.

Public indexing can omit private, new, unindexed and non-default-branch work. Search may miss a parser with different names. Repeat checks immediately before registration/development.

## Nearest existing package: not standard EDN text

At [Cirru/cirru-edn.mbt dbbb6fa](https://github.com/Cirru/cirru-edn.mbt/tree/dbbb6fa87450d2e06479f0bdf757a3a3e5adb965), the actual [src/lib.mbt](https://github.com/Cirru/cirru-edn.mbt/blob/dbbb6fa87450d2e06479f0bdf757a3a3e5adb965/src/lib.mbt) shows `Edn::parse` calling `Cirru::parse`. Formatting calls `assemble_cirru_node` and `Cirru::format`. Its README demonstrates `atom 1`; collection construction uses Cirru nodes, and strings can use Cirru's `|` representation. A standard document such as `{:deps {org.clojure/clojure {:mvn/version "1.12.0"}}}` uses a different grammar. Similar value names alone do not make the text formats interchangeable.

This gap is specifically a standard EDN reader/writer. It is not evidence that all extensible data notation or all Lisp parsing is missing from MoonBit.

## Mature references and consumers

| Source | Verified use in this proposal |
| --- | --- |
| [EDN spec at a51127a](https://github.com/edn-format/edn/tree/a51127aecd318096667ae0dafa25353ecb07c9c3) | Defines standard element grammar and extensibility; authoritative boundary over implementation-specific extensions |
| [Clojure deps.edn reference](https://clojure.org/reference/deps_edn) | Production format used by Clojure CLI and tools.deps for paths, dependencies and aliases |
| [Datomic EDN reference](https://docs.datomic.com/reference/edn.html) | Typed transaction/query/data notation; an interoperability use, not a commitment to implement its network client |
| [Python edn_format at 4e33bca](https://github.com/swaroopch/edn_format/tree/4e33bcaf08539fde4990349ae3e9194c10bc8566) | Mature reader/writer with `loads`, `loads_all`, `dumps`, custom tags and tests; actual LICENSE.txt is Apache-2.0 |

No library download count was verified. The recommendation relies on established consumers and concrete interchange needs.

## Tests: useful but not a ready-made standard certification

Python [tests.py](https://github.com/swaroopch/edn_format/blob/4e33bcaf08539fde4990349ae3e9194c10bc8566/tests.py) contains lexer/parser, round-trip, unicode, discard, custom-tag and collection cases. It also includes ratio, radix, metadata and permissive keyword behavior beyond the selected standard boundary. Extract only applicable cases with attribution; maintain a manifest explaining exclusions. Do not promise that passing the unfiltered suite proves spec compliance.

Clojure's [EDN tests](https://github.com/clojure/clojure/blob/33fb064dee4cf8decdae71ed93f1a6262f7a4c28/test/clojure/test_clojure/edn.clj) at the inspected version define generative round-trip properties. They are not a comprehensive standalone golden corpus; building a differential harness and standards-only expected values requires work. They carry EPL-1.0 notices. Oracle output needs typed normalization because map/set order and host number types differ.

## Recommendation

Recommend initiation with a strict conformance and interoperability focus. It has a documented standard, mature implementations and a specific distinction from Cirru EDN. Prioritize it only if the owner is willing to finish precise numbers, collection semantics and tags; a string-only/scalar subset would not deliver the claimed value. Reserve **64–80 hours**, plus **16–24 hours** if learning the domain. The recorded searches and pinned commits are in [evidence/recheck.json](../evidence/recheck.json). No tests were executed in this pass.

## Original planning estimate and remaining risks

Estimate **8–10 working days of 8 hours (64–80 hours)** for an experienced MoonBit developer: 1–2 days for the model/number policy, 3 days for lexing and reading, 1–2 days for writing/tags, 2 days for conformance/differential tests, and 1 day for examples, docs and CI. Learning EDN or parser design can add 2–3 working days. No acceptance guarantee is implied.

The main costs are precise decimals and large integers, structural collection keys, tag validation and standards-only test curation. Existing Python/Clojure tests include extensions or runtime semantics beyond EDN, so an unfiltered copied suite is not a valid acceptance specification. This topic has a narrower consumer base than general JSON; its value depends on faithful interoperability, not adding another generic configuration format.
