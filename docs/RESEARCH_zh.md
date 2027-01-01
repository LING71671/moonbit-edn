# 查重与生态价值复核

[English](RESEARCH.md) | [项目说明](../README_zh.md)

2027-01-01 发布前复查时，`moon search edn` 已列出支持 EDN 读写的 [`jqlssg/moonedn@0.1.8`](https://mooncakes.io/docs/jqlssg/moonedn)。下文保留 2026-11-01 的历史检索记录。

检查日期为 **2026-11-01，Asia/Shanghai**。结论：**记录的公开检索范围内未找到标准 EDN 读写库**，不保证全世界无人实现。

## 实际检索

已检查 [Mooncakes 全量元数据](https://mooncakes.io/api/v0/modules) **3,518 条记录**的包名、说明和关键词。EDN、Clojure、Cirru 相关候选为 `tiye/cirru-edn` 与 `tiye/cirru-parser`；宽松子串正则还命中一个无关优化库，已作为噪声排除。

GitHub 仓库查询 `edn moonbit`、`EDN language:MoonBit` 找到 Cirru 实现及三个相关分支/镜像，`clojure moonbit` 为 0。代码查询 `parse_edn`、`read_edn`、`EDN reader` 均限定 MoonBit，结果为 0。宽泛的 `edn extension:mbt` 有 1,596 条结果，首页包含 Cirru 及 Office/数据等无关子串；只检查了前列结果，没有逐页检查全部文件，不能宣传成“已检查 1,596 份源码”。一次带 `in:name` 的代码查询报 HTTP 422，未计作缺失证据。网页补查未找到另一个标准实现。

公开搜索可能漏掉私有、新建、未索引和非默认分支项目，也可能漏掉不同命名的解析器。报名与开发前需要重查。

## 最近似库的实际差距

检查版本为 [Cirru/cirru-edn.mbt dbbb6fa](https://github.com/Cirru/cirru-edn.mbt/tree/dbbb6fa87450d2e06479f0bdf757a3a3e5adb965)。[src/lib.mbt](https://github.com/Cirru/cirru-edn.mbt/blob/dbbb6fa87450d2e06479f0bdf757a3a3e5adb965/src/lib.mbt) 中 `Edn::parse` 调用 `Cirru::parse`；格式化经过 `assemble_cirru_node` 与 `Cirru::format`。README 示例是 `atom 1`，集合以 Cirru 节点表示，字符串可用 `|` 语法。它与 `{:deps {org.clojure/clojure {:mvn/version "1.12.0"}}}` 这类标准 EDN 文档的文本语法不同。

本项目补的是标准 EDN 读写，不能把查重结果扩大为“MoonBit 没有任何可扩展数据表示或 Lisp 解析器”。

## 成熟参照与采用

| 来源 | 本项目据此确认的内容 |
| --- | --- |
| [EDN 规范 a51127a](https://github.com/edn-format/edn/tree/a51127aecd318096667ae0dafa25353ecb07c9c3) | 标准语法和扩展边界，应优先于单个库的自定义扩展 |
| [Clojure deps.edn](https://clojure.org/reference/deps_edn) | CLI 与 tools.deps 已用它存路径、依赖和别名 |
| [Datomic EDN 文档](https://docs.datomic.com/reference/edn.html) | 真实事务、查询和数据表示；本项目不承诺联网客户端 |
| [Python edn_format 4e33bca](https://github.com/swaroopch/edn_format/tree/4e33bcaf08539fde4990349ae3e9194c10bc8566) | 已有读写、自定义标签和测试，真实 LICENSE.txt 为 Apache-2.0 |

未验证下载量，不填推测数字；建议依据是成熟消费者和具体数据互通用途。

## 测试材料的边界

Python [tests.py](https://github.com/swaroopch/edn_format/blob/4e33bcaf08539fde4990349ae3e9194c10bc8566/tests.py) 包含词法、解析、往返、Unicode、丢弃表达式、标签和集合测试，但也包含标准首版范围之外的分数、进制数字、元数据和宽松关键词行为。只能带署名筛选适用案例，并在清单说明排除原因，不能整套照搬后宣称标准认证。

检查的 Clojure [EDN 测试](https://github.com/clojure/clojure/blob/33fb064dee4cf8decdae71ed93f1a6262f7a4c28/test/clojure/test_clojure/edn.clj) 是生成式往返性质测试，不是完整独立的金样语料。建立外部对照和标准期望值需要额外工作，文件带 EPL-1.0 声明。宿主数值类型、映射/集合顺序不同，对照时必须采用带类型的归一表示。

## 建议

建议按标准一致性和互通基础库立项：有确定规范、成熟上游，与 Cirru EDN 的差别清楚。前提是完成精确数字、集合语义与标签；仅做字符串和简单标量子集不足以兑现项目价值。估算 **64–80 小时**，学习领域另留 **16–24 小时**。实际查询和固定提交见 [evidence/recheck.json](../evidence/recheck.json)。本轮没有执行测试。

## 原始规划工时与剩余风险

熟悉 MoonBit 的开发者预计 **8–10 个工作日，每日 8 小时，共 64–80 小时**：值模型和数字策略 1–2 日，词法和读取 3 日，写出与标签 1–2 日，一致性和差分测试 2 日，示例文档及 CI 1 日。学习 EDN 或解析器另留 2–3 日，不能保证验收结果。

主要成本是精确十进制/大整数、集合作为键、标签校验和标准测试筛选。Python/Clojure 现成测试有超出 EDN 的扩展或运行时语义，不能整套照搬。EDN 用户群比 JSON 窄，项目价值在于正确互通，不能只以“新增一种配置格式”作为卖点。
