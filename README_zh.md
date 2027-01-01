# MoonBit EDN

[English](https://github.com/LING71671/moonbit-edn/blob/main/README.md) | [查重记录](https://github.com/LING71671/moonbit-edn/blob/main/docs/RESEARCH_zh.md) | [验收清单](https://github.com/LING71671/moonbit-edn/blob/main/docs/ACCEPTANCE_zh.md)

标准 Extensible Data Notation 的纯 MoonBit 读写库，在解析和写回时保留 EDN 的类型与精度。

## 安装与使用

在使用方的 MoonBit 模块中添加 [`LING71671/edn`](https://mooncakes.io/docs/LING71671/edn)。

```sh
moon add LING71671/edn@0.1.0
```

在 `moon.pkg` 的 `import` 块中加入这个包。

```moonbit
import {
  "LING71671/edn",
}
```

下面的测试读写一条包含精确小数和集合的记录。

```moonbit
test "EDN round trip" {
  let value = @edn.read_one("{:amount 0.10000000000000000001M :ids #{1 2}}")
  let text = @edn.write(value)
  assert_true(@edn.read_one(text) == value)
}
```

`read_one` 要求恰好一个值，`read_all` 读取全部值。使用 `Reader::new(input)` 和 `Reader::next()` 可以逐个读取。错误、资源限制、相等性和精确数字表示见 [API 文档](https://github.com/LING71671/moonbit-edn/blob/main/docs/API_zh.md)。

## 从源码构建

最近一次验证使用 [MoonBit SDK](https://www.moonbitlang.com/download/) 1.0 RC3（`moon 0.1.20261218`、`moonc v1.0.0-rc3+59b6157b9`）。如果安装了多套 SDK，可用 `moon version --all` 确认当前版本和路径。

```sh
moon fmt --check
moon check --deny-warn
moon build
moon test --target wasm-gc
moon test --target native
moon run cmd/examples
```

库和 MoonBit 测试仅依赖 SDK。各后端实测结果及可选的 Python 检查见[验证记录](https://github.com/LING71671/moonbit-edn/blob/main/docs/VALIDATION_zh.md)。

## 问题与生态价值

EDN 中的关键词、符号、集合、非字符串映射键和带标签值不能无损转成普通 JSON。处理 Clojure 项目文件或 EDN 数据的 MoonBit 工具，需要直接保留这些语义。

这不是新设计的格式，已有[公开规范](https://github.com/edn-format/edn)。Clojure CLI 和 tools.deps 使用 [deps.edn](https://clojure.org/reference/deps_edn)，Datomic 官方文档使用 [EDN 表示事务、查询和数据](https://docs.datomic.com/reference/edn.html)，Python [edn_format](https://github.com/swaroopch/edn_format) 有成熟的 Apache-2.0 读写实现和测试。

MoonBit 生态中还有支持 EDN 读写的 [`jqlssg/moonedn`](https://mooncakes.io/docs/jqlssg/moonedn)，以及使用 Cirru 语法的 [`tiye/cirru-edn`](https://github.com/Cirru/cirru-edn.mbt)。

## 三个可执行用途

| 用户任务 | 输入 | 处理 | 输出与可观察结果 |
| --- | --- | --- | --- |
| 查看 Clojure 项目依赖 | 含命名空间符号、关键词、映射和向量的 `deps.edn` | 读出带类型的值，遍历 `:deps`、`:aliases` | 依赖摘要或有效的 EDN 改写结果；单纯解析无需 Clojure/JVM |
| 离线生成数据库事务 | MoonBit 构造的事务映射，含关键词属性、整数、UUID/时间或自定义标签 | 构造类型化值，写出 EDN 并重新读取 | 保留非 JSON 类型的事务数据文件；不负责连接或提交给 Datomic |
| 交换丰富的数据记录序列 | 连续 EDN 表达式，含集合、列表/向量、精确小数及自定义标签 | 逐个读取、处理字段、重新写出 | 保留类型和精度的等价值序列；不要求保留原始排版 |

执行 `moon run cmd/examples` 可运行全部三个场景。本地执行会输出依赖摘要，验证事务与记录的读写往返，并处理三条记录；不进行依赖求解或向数据库提交事务。

## 数据模型与范围

已支持标量、字符串/字符与转义、命名空间符号/关键词、64 位整数、`N` 任意精度整数、有限双精度数与 `M` 精确小数、列表、向量、映射、集合、注释、逗号空白、丢弃表达式和标签。校验 `#inst`、`#uuid`；未知标签按调用方配置保留或拒绝，丢弃内容也应用该策略，绝不执行代码。

已实现单值、连续多值、全部读取与确定性写出。解析错误携带 UTF-16 偏移和从 1 开始的行列位置。默认限制为 128 层嵌套、65,536 个词元单元、1,048,576 个输入单元和总计 100,000 个值，包含嵌套及丢弃内容。精确小数指数限制为 ±1,000,000；写出预算另设，读取较大输出可能需要调整读取限制。

类型模型保留集合和数值类别。列表与向量按序列比较，但保留构造器区别；映射和集合顺序不影响相等性与哈希。重复键和元素会被拒绝。大整数和精确小数采用无损规范化文本，不提供运算 API。值作为哈希键时，不应修改内部嵌套数组。

不做 Clojure 求值、条件读取、引用/解引用宏、分数、进制数字扩展、命名空间映射简写、保留源码/注释的编辑、依赖求解或联网 Datomic 客户端。支持从整段字符串逐个读取，不接收分块 UTF-8 输入。

## 架构

| 层 | 职责 |
| --- | --- |
| 值模型 | 有类型的标量、集合、标签、精确数字及相等/哈希 |
| 词法与位置游标 | 词元边界、转义和错误位置 |
| 读取器 | 嵌套集合、丢弃规则、多表达式与资源限制 |
| 标签策略 | 标准标签校验和未知标签处理 |
| 写出与示例 | 有效且确定的 EDN 输出与三个完整演示 |

## 许可证与状态

实现采用 [Apache-2.0](https://github.com/LING71671/moonbit-edn/blob/main/LICENSE)。测试均为项目原创样例，未复制上游实现或测试语料。Python `edn_format` 与 Clojure 作为外部参考，遵守各自许可证。Unicode 符号字母使用生成的 Unicode 15.1 表；已知正闰秒表需要随新公告维护。

未完成事项见[验收清单](https://github.com/LING71671/moonbit-edn/blob/main/docs/ACCEPTANCE_zh.md)，检索记录见 [evidence/recheck.json](https://github.com/LING71671/moonbit-edn/blob/main/evidence/recheck.json)。
