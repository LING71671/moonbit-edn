# EDN 外部对照验证

[English](ORACLE.md) | [项目](../README_zh.md)

## 已记录结果

2026-11-02 首次验证和 2027-01-01 使用 MoonBit 1.0 RC3 复测时，
`scripts/differential.py` 每次均通过 **68 次语义比较**，覆盖 29 个
原创合法输入用例，以及三个可执行示例实际生成的五个数据形式。每个输入先与
MoonBit 读取结果的归一化表示比较，再由 Python 独立读取 MoonBit 写出的文本
进行第二次比较。示例涵盖依赖映射、离线事务与连续记录。这是明确界定范围的
对照验证，不代表完整 EDN 一致性测试已通过。

## 在 Windows 上复现

需要已安装 MoonBit 工具链且 native 后端可用。创建独立 Python 环境，安装
固定提交和确切版本：

```powershell
$venv = Join-Path $env:LOCALAPPDATA 'moonbit-edn-oracle-313'
uv venv $venv --python 3.13.14
$python = Join-Path $venv 'Scripts\python.exe'
uv pip install --link-mode copy --python $python 'edn-format @ git+https://github.com/swaroopch/edn_format.git@4e33bcaf08539fde4990349ae3e9194c10bc8566' 'ply==3.11' 'pyrfc3339==2.1.1' 'pytz==2026.6'
& $python scripts\differential.py
```

实测使用 CPython 3.13.14。可将 `$venv` 改为自己的虚拟环境目录。安装时使用 `--link-mode copy`，清理 uv 缓存后仍能使用这个环境。
发行包显示 `edn-format==0.8.0`；脚本通过安装
元数据检查 Git 提交，同时核对全部依赖版本。脚本调用
`moon run --target native cmd/examples` 和 `cmd/oracle`。对照桥接程序读取
`--edn` 后的参数，输出包含输入、写出文本和类型归一化结果的 JSON 行。
比较脚本本身不会执行安装操作。

## 归一化与覆盖范围

原创用例覆盖标量、有符号 64 位边界、大整数、精确十进制、有限浮点数、转义
字符串、命名与 Unicode 字符、符号与关键字、列表与向量区分、非字符串键映射、
集合、注释、逗号、丢弃语法、`#inst`、`#uuid` 和保留数据的 `#app/point`。
没有复制上游测试用例或实现源码。

归一化保留字符串与字符、列表与向量以及数值类型的区分。Python 会丢失 `N`
后缀带来的整数类别，因此两种整数使用同一比较表示；MoonBit 的类别保留行为由
本地测试验证。精确十进制转为系数和指数文本，不经过浮点数，也不使用受上下文
精度影响的十进制舍入。映射项和集合元素按归一化表示排序。唯一的自定义标签由
纯函数处理器保留。

## 排除项与限制

非法输入接受策略、重复项策略与资源限制由本地测试检查，不根据 Python 行为
推断。排除比例数、八进制与进制扩展、元数据、读取时执行及其他 Clojure 扩展。
当前用例集不比较代理对处理、全部 Unicode 名称、带符号零表示、跨数值类型键
冲突及不带后缀的整数溢出。时间标签仅比较 UTC 整秒文本；其他时区偏移和小数
秒形式不在该用例集内。这里没有记录 Clojure 对照运行、生成式差分用例或完整
上游测试套件结果。
[固定版本 EDN 规范](https://github.com/edn-format/edn/tree/a51127aecd318096667ae0dafa25353ecb07c9c3)
定义预期边界；
[Python 实现](https://github.com/swaroopch/edn_format/tree/4e33bcaf08539fde4990349ae3e9194c10bc8566)
仅提供对照证据。
