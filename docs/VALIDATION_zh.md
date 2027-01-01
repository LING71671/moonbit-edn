# 验证记录

[English](VALIDATION.md) | [项目](../README_zh.md) | [验收清单](ACCEPTANCE_zh.md)

## 2027-01-01 发布 0.1.0

[GitHub Actions](https://github.com/LING71671/moonbit-edn/actions/runs/53131211099) 在独立的 Ubuntu 环境中构建了[提交 `5f53b85`](https://github.com/LING71671/moonbit-edn/commit/5f53b85fdc568911aa29b390ddd986b7b327aaac)。native 和 wasm-gc 均通过格式检查、无警告检查、构建、测试和示例运行，native 任务还校验了生成文件。

统一换行符后，从 [Mooncakes](https://mooncakes.io/docs/LING71671/edn) 安装的 18 个文件均与该提交一致。在 Windows 上的独立模块中执行 `moon add LING71671/edn@0.1.0`，将 README 的导入声明放入 `moon.pkg`，测试放入 `example.mbt`。通过 `moon check --deny-warn` 后，分别用 native 和 wasm-gc 执行 `moon test`，两次往返测试均通过。

## 2027-01-01 MoonBit 1.0 RC3 复测

工具版本为 `moon 0.1.20261218`、`moonrun 0.1.20261218`、`moonc v1.0.0-rc3+59b6157b9`。测试分别在 Windows 和 WSL 2 的 Debian 13 x86-64 独立源码目录中执行。本次迁移更新了特征派生语法、整数解析的进制参数和哈希集合插入方法，公开接口签名与 EDN 数据模型保持不变。

| 检查 | 实测结果 |
| --- | --- |
| `moon fmt --check` 和 `moon info --target native,wasm-gc` | 两个系统均通过，生成的接口文件一致 |
| 分别指定后端执行 `moon check --deny-warn` 和 `moon build` | 两个系统的 native 和 wasm-gc 均通过 |
| `moon test --target native` 和 `moon test --target wasm-gc` | 每个系统的每个后端均为 130 项通过，0 项失败 |
| 分别指定后端执行 `moon run cmd/examples` | 两个系统的两个后端均成功运行三个场景 |
| `python scripts/generate_fixtures.py --check` | 82 项生成测试与清单一致 |
| `python scripts/generate_unicode.py --check` | Unicode 15.1.0 的 658 个字母区间与仓库中的表一致 |
| Windows 上的 [Python 对照](ORACLE_zh.md) | 68 次语义比较全部通过 |

Windows 上另用 RC3 验证了默认 wasm 后端和 JS 后端，各通过 130 项测试。使用 `moonc v1.0.0-rc1+3c0520448` 复查兼容性时，native 和 wasm-gc 也分别通过无警告检查和全部 130 项测试。

两项生成检查使用 Python 3.13 和 SDK 自带的 `moonfmt`。去掉对应命令中的 `--check` 可重新生成文件。使用 `moon info` 重新生成公开接口。

## 2026-11-02 首版验证

记录日期为 2026-11-02，系统为 Windows，工具版本为 `moon 0.1.20261028`、`moonc v0.10.18+6c83a7f62`、`moonrun 0.1.20261028`。未使用第三方 MoonBit 依赖。

| 检查 | 实测结果 |
| --- | --- |
| `moon check --deny-warn` | 通过，无警告 |
| `moon check --deny-warn --target native` | 通过，无警告 |
| `moon fmt --check` | 通过 |
| `moon test --target wasm-gc` | 130 项通过，0 项失败 |
| `moon test --target native` | 130 项通过，0 项失败 |
| `moon build --target native` | 通过，生成示例和对照桥接程序 |
| `moon run cmd/examples` 及 `--target native` | 三个场景执行成功 |
| `python scripts/generate_fixtures.py --check` | 82 项生成测试与清单一致 |

测试总数包含跨 11 类特性的 **82 个原创样例**，以及读取、写出、标量/相等/哈希、标签与场景测试。其中一个固定种子测试使用 `0xED020026` 生成 **512 个值**，逐一校验语义往返、相等哈希和写出稳定性。这是三种不同口径，不能相加称为 642 个独立测试。

## 场景证明的行为

依赖示例输出 `dependency: org.clojure/clojure 1.12.0` 和重新写出的有效 EDN。事务示例构造带类型的 UUID 和精确小数，不向数据库提交。连续读取处理三条记录，保留大整数、精确小数、自定义标签和集合。

原创[样例清单](fixtures.json)是 `fixtures_test.mbt` 的来源。生成测试覆盖数字边界、畸形名称/转义/容器、重复键/元素、标签、尾随值、丢弃和配置限制。另有构造器类型测试，防止抹平数字或集合类别。

## 外部对照与剩余工作

可选 Python 对照的准确提交、依赖版本、规范化规则、命令、实测结果和排除项见 [ORACLE_zh.md](ORACLE_zh.md)。它覆盖明确的有效输入子集，不代表整个样例清单或拒绝策略。

[GitHub Actions 工作流](https://github.com/LING71671/moonbit-edn/actions/workflows/ci.yml) 安装当时的官方 SDK，检查 native 和 wasm-gc，并在 native 任务中校验生成文件。工作流已通过本地 `actionlint` 检查。Clojure 对照、更广泛的生成式差分、性能测量和比赛报名仍待完成。未复制上游测试语料，也未宣称完整标准认证。
