# API 与数据语义

[English](API.md) | [项目](../README_zh.md) | [用例清单](fixtures.json)

## 读取与写入

将根包 `LING71671/edn` 以 `edn` 导入。以下调用在失败时抛出 `EdnError`。

```moonbit
let value = @edn.read_one("{:enabled true :items [1 2]}")
let text = @edn.write(value)
let forms = @edn.read_all("nil 42 :ready")
let reader = @edn.Reader::new("1 2")
let first = reader.next() // Some(Integer(1))
```

`read_one` 要求恰好一个保留值；空输入或多余值报错。尾部注释与丢弃形式仍会被消费和验证。`read_all` 对空输入返回空数组。`Reader::next` 在一个已提供的字符串上逐个读取，结束时返回 `None`，不接收分块字节输入。解析失败后应丢弃该 reader。

`write` 输出确定性的 EDN：保留列表与向量顺序，按序列化后的键或元素排列映射与集合。不保留原始空白、注释、数字写法及映射/集合顺序。手工构造的无效值、重复映射键与重复集合元素会报错。

## 值、数字与相等性

`Value` 提供 `Nil`、`Bool`、`Text`、`Character`、`Symbol`、`Keyword`、四种数字构造器、`List`、`Vector`、`Map`、`Set` 和 `Tagged`。`Keyword` 的字符串不含开头冒号。`Value::get(key)` 使用结构相等性查找映射，返回可选值。

| 数字构造器 | 表示与行为 |
| --- | --- |
| `Integer(Int64)` | 有符号 64 位整数；超出范围须显式使用 `N` 后缀。 |
| `BigInteger(String)` | 带可选负号的十进制数字，长度受资源限制；写出时添加 `N`。 |
| `Float(Double)` | 有限二进制双精度数；输出含小数点或指数。 |
| `Decimal(String)` | 精确系数与指数的字符串，写出时添加 `M`；`123.4500M` 规范化为 `12345e-2M`，零规范化为 `0e0M`。 |

输入数字指数及规范化后的十进制指数必须位于 −1,000,000 到 +1,000,000。大整数与十进制数保留精度；目前不提供算术 API。数字类别分别比较。十进制规范化不保留源文本的小数位数。二进制浮点数可能舍入或下溢；精确值应使用 `M`。

列表与向量在对应元素相等时相等，但构造器和写出的括号仍保持区别。映射与集合顺序不影响相等性或哈希值。reader 与 writer 按这些规则拒绝重复项，包括结构相等的集合键。相等与哈希的输入应为有效、有限、无环的值。值包含可变数组：作为哈希键使用期间，不要修改该值及其任何嵌套内容。writer 会校验手动构造的值并限制遍历预算。

## 标签与标准边界

标签保留为 `Tagged(name, payload)` 数据，不执行代码。默认保留未知标签。`reject_unknown_tags: true` 会拒绝未知标签，丢弃形式内同样适用；目前没有注册标签处理函数的 API。

`#uuid` 要求 8-4-4-4-12 分组的十六进制字符串，比较时忽略字母大小写。`#inst` 要求包含时区偏移的公历 RFC 3339 时间戳；不同偏移及小数尾零表示的同一时刻相等，比较不经过浮点数。写出时保留标签负载的原始字符串。允许小写 `t`/`z` 和 `-00:00`。闰秒仅接受截至 2016-12-31 已公布的 27 次正闰秒及其偏移表示；依据为[更新至第 72 号公告的 IERS 表](https://hpiers.obspm.fr/iers/bul/bulc/Leap_Second.dat)。未来公布新闰秒时需要更新表。

不支持 Clojure 求值、引用/解引用、reader 条件式、分数、进制扩展、元数据和命名空间映射简写。

## 限制与错误

所有 reader 入口均接受可选 `ReadOptions`。默认值为 `max_depth: 128`、`max_token_length: 65536`、`max_input_length: 1048576`、`max_forms: 100000`、`reject_unknown_tags: false`。限制不得为负数。字符串长度与源偏移按 UTF-16 码元计算。形式数量包含嵌套和丢弃的形式，不仅计算返回的顶层值。集合、标签和丢弃形式消耗嵌套深度。

`ParseError(message, location)` 包含从零开始的 UTF-16 `offset`，以及从一开始的 `line`/`column`；CRLF 算作一次换行。`WriteError(message)` 不含源位置。writer 固定限制为 128 层嵌套边、100,000 个值节点、8,388,608 个 UTF-16 输出码元。这些是验证限制，不保证流式内存使用。

原创[用例清单](fixtures.json)用于生成可执行测试。实测结果见[验证记录](VALIDATION_zh.md)，可选外部对照的范围与排除项单独记录在 [ORACLE_zh.md](ORACLE_zh.md)。
