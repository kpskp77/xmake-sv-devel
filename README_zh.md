# xmake-sv-devel

[English](README.md) | 简体中文

基于 [xmake](https://xmake.io) 原生 addon 插件机制实现的 SystemVerilog 包管理与仿真构建。

`xmake-sv-devel` 让 xmake 能够直接构建并运行 SystemVerilog 仿真，同时把所依赖的 SystemVerilog IP 当作普通的 xmake 源码包来管理：`add_requires()` 负责解析、安装和锁定 IP，addon 收集该 IP 安装后的源码、公开 include 目录和宏定义。

- 两条规则：`add_rules("@addon/sv-devel/binary")` 构建仿真，`add_rules("@addon/sv-devel/library")` 描述 IP 库工程
- IP 包和同工程的 `add_deps()` 库 target 源码会自动参与编译，无需手动 `add_files()` 依赖源码
- 后端支持 [Icarus Verilog](https://steveicarus.github.io/iverilog/)、[Verilator](https://www.veripool.org/verilator/)（5.0+，`--binary`）与 [Synopsys VCS](https://www.synopsys.com/verification/simulation/vcs.html)
- `xmake run` 会把 plusargs 和命令行参数传给仿真
- 生成 filelist（`.f`），方便对接其他仿真器或工具
- IP 包是普通的 xmake 库工程，按源码安装；源码在 IP 工程中显式声明，include 目录和宏定义使用标准 target 接口

## 环境要求

| 工具 | 版本 |
| --- | --- |
| xmake | >= 3.1.2（addon 自 3.1.1 起支持） |
| iverilog 后端 | Icarus Verilog >= 11 |
| verilator 后端 | Verilator >= 5.0（需要 `--binary` 与 `--timing`） |
| vcs 后端 | Synopsys VCS（64 位，使用 `-full64`） |

仿真器可以来自 `PATH`，也可以来自 xmake 包（`add_requires("iverilog")`、`add_requires("verilator")`）。VCS 从 `PATH`（或 `$VCS_HOME/bin`）中查找。

## 安装

```console
git clone https://github.com/kpskp77/xmake-sv-devel.git
cd xmake-sv-devel
xmake addon --install .
xmake addon --list
```

addon 会被安装到 xmake 全局目录（`~/.xmake/addons/sv-devel`），因此所有工程都可以直接使用。

如需在工程中锁定 addon（可选，需要配置 addon 仓库），可以添加：

```lua
add_addons("sv-devel")
```

## 快速开始

`xmake.lua`：


```lua
set_project("hello-sv")
set_version("0.1.0")

package("svip_counter")
    set_sourcedir(path.join(os.scriptdir(), "ip"))
    on_install(function (package)
        import("package.tools.xmake").install(package)
    end)
package_end()

add_requires("svip_counter")

target("tb")
    add_rules("@addon/sv-devel/binary")
    add_files("src/*.sv")
    add_packages("svip_counter")
    add_values("sv.top", "tb")
    set_languages("v1800-2012")
```

`ip/xmake.lua`：

```lua
set_project("svip_counter")
set_version("0.1.0")

target("svip_counter")
    add_rules("@addon/sv-devel/library")
    add_files("rtl/**.sv")
    add_headerfiles("rtl/include/**.svh")
    add_includedirs("rtl/include", { public = true })
    add_defines("COUNTER_WIDTH=4", { public = true })
end
```

```console
xmake                    # 生成并构建仿真程序
xmake run tb             # 运行仿真
xmake run tb -- +EXTRA   # 把 +EXTRA 传给仿真
```

IP 包 `svip_counter` 是一个普通的 xmake 库工程，通过 `package.tools.xmake.install` 以源码方式安装到工程的包目录中。它会把自己的公开 include 目录、宏定义以及显式声明的源码一起安装，这些源码会和 `src/tb.sv` 一起编译进 `tb`。

## IP 包

IP 包就是一个普通的 xmake 源码包，其源码目录是一个小型的 xmake 库工程。包定义只需要指向该工程，并使用标准 xmake 包工具进行安装：

```lua
package("svip_counter")
    set_sourcedir(path.join(os.scriptdir(), "ip"))
    on_install(function (package)
        import("package.tools.xmake").install(package)
    end)
package_end()
```

IP 库工程像普通 xmake target 一样声明源码、头文件、公开 include 目录和公开宏定义：

```lua
target("svip_counter")
    add_rules("@addon/sv-devel/library")
    add_files("rtl/**.sv")
    add_headerfiles("rtl/include/**.svh")
    add_includedirs("rtl/include", { public = true })
    add_defines("COUNTER_WIDTH=4", { public = true })
end
```

当前阶段该库规则按 header-only target 安装，不会产出编译后的库或仿真可执行文件，但在正常的 xmake build（包括安装包时）中会对源码执行纯语法检查：`iverilog -tnull`、`verilator --lint-only` 或 `vcs -parse_only`，并生成一个虚拟顶层模块。源码通过 `add_files()` 显式声明，不会通过扫描源码目录发现文件；IP 工程下未声明的测试平台或其他无关文件不会被处理。该规则会把声明的文件复制到包安装目录，保持相对于 IP 工程的路径不变，同时为 addon 写入内部包元数据。安装包时 xmake 仍会执行标准的 configure、build 和 install 流程。

只有 `add_includedirs(..., { public = true })`、`add_defines(..., { public = true })` 以及对应的 `interface` 形式会导出给使用该包的目标。公开 include 目录必须位于 IP 工程目录内；addon 会把它们解析为相对于包安装目录的路径，并与公开宏定义和已安装源码一起传给仿真器。生成的元数据位于包安装目录下的 `share/sv-devel/`，属于 addon 的内部产物。

IP 包可以通过标准包 `add_deps()` 依赖其他 IP 包；xmake 会安装这些依赖，addon 会按依赖顺序递归收集它们的元数据。IP 工程自身也应使用标准的 `add_requires()` 和 `add_packages()` 声明它使用的包，这样语法检查才能看到这些包的源码、公开 include 目录和宏定义。与其他 xmake 源码包一样，依赖包的 recipe 必须能从某个仓库获取（本地包可通过 `add_repositories()` 注册）。

## 同工程的库 target

同一工程中的库 target 可以通过 `add_deps()` 共享：

```lua
target("counter")
    add_rules("@addon/sv-devel/library")
    add_files("rtl/counter.sv")
    add_includedirs("rtl/include", { public = true })
    add_defines("COUNTER_WIDTH=4", { public = true })

target("tb")
    add_rules("@addon/sv-devel/binary")
    add_files("src/tb.sv")
    add_deps("counter")
    add_values("sv.top", "tb")
```

binary target 会按依赖顺序递归收集使用 library 规则的依赖 target 的 `.sv`/`.v` 源码，并放在自身源码之前编译。所有依赖的公开/interface include 目录和宏定义都会按标准 xmake `add_deps()` 语义继承。循环依赖由 xmake 报错。无需再通过 `add_files()` 手动把依赖源码添加到使用方 target。

## 配置项

| 配置项 | 默认值 | 说明 |
| --- | --- | --- |
| `sv.simulator` | `iverilog` | 仿真后端：`iverilog`、`verilator` 或 `vcs` |
| `sv.top` | - | 顶层模块；verilator 必需，iverilog 可选（`-s`），vcs 可选（`-top`） |
| `sv.flags` | - | 传给仿真器的额外参数，可多次添加 |
| `sv.plusargs` | - | `xmake run` 时传给仿真的 plusargs（在命令行参数之前） |
| `sv.timing` | `true` | 给 verilator 传 `--timing`（仿真 `#delay` 必需） |
| `sv.filelist` | `true` | 在 target autogen 目录生成 `<target>.f` |

同时也接受 `iverilog.flags`、`verilator.flags` 和 `vcs.flags`，这样可以不依赖 `sv.simulator` 单独为某个后端设置参数。

### 类型化配置接口

上面的 `sv.*` 配置项也可以通过更明确的 target 接口设置。在 `xmake.lua` 中引入一次 addon 接口文件，然后在 target 中使用 `set_simulator`、`set_top` 等：

```lua
includes("@addon/sv-devel/sv")

target("tb")
    add_rules("@addon/sv-devel/binary")
    add_files("src/*.sv")
    add_packages("svip_counter")
    set_simulator("vcs")
    set_top("tb")
    add_plusargs("+VERBOSE")
    add_svflags("-debug_access+all")
end
```

| 接口 | 等价配置项 |
| --- | --- |
| `set_simulator(name)` | `set_values("sv.simulator", name)` |
| `set_top(name)` | `set_values("sv.top", name)` |
| `add_plusargs(...)` | `add_values("sv.plusargs", ...)` |
| `add_svflags(...)` | `add_values("sv.flags", ...)` |
| `set_timing(enabled)` | `set_values("sv.timing", enabled)` |
| `set_filelist(enabled)` | `set_values("sv.filelist", enabled)` |

这些接口属于 target 作用域，但 xmake 也允许在全局作用域中调用它们，为所有 target 设置项目级默认值；同一配置项在 target 中的设置会覆盖全局设置。没有引入接口文件时，仍然可以使用通用的 `add_values()` 方式。

```lua
target("tb")
    add_rules("@addon/sv-devel/binary")
    add_files("src/*.sv")
    add_packages("svip_counter", "uvm")
    add_values("sv.simulator", "verilator")
    add_values("sv.top", "tb")
    add_values("sv.plusargs", "+VERBOSE")
    add_values("verilator.flags", "--trace-vcd")
```

语言版本使用 `set_languages("v1800-2012")`；未设置时默认使用 `v1800-2012`。target 上通过 `add_defines()` / `add_includedirs()` 设置的宏和 include 目录同样会传给仿真器，IP 包导出的也会一并传入。

## 工具链选择

规则会自动选择工具链：

- 来自 `PATH` 的 `iverilog` / `verilator`
- 如果 target 依赖了同名包（`add_requires("iverilog")`），则使用 `iverilog@iverilog` / `verilator@verilator`
- 来自 `PATH`（或 `$VCS_HOME/bin`）的 `vcs`，使用 addon 提供的 `@addon/sv-devel/vcs` 工具链

如果 target 已经通过 `set_toolchains(...)` 指定了工具链，addon 不会覆盖。

## Filelist

每个 target 都会生成 filelist，可以交给其他仿真器、lint 或综合工具使用：

```console
cat build/.gens/tb/linux/x86_64/release/sv/tb.f
// generated by xmake-sv-devel, do not edit
+incdir+/path/to/ip/rtl/include
+define+COUNTER_WIDTH=4
/path/to/ip/rtl/counter.sv
/path/to/project/src/tb.sv
```

可以通过 `add_values("sv.filelist", false)` 关闭。

## 开发

```console
just test       # 或者：xmake l tests/run.lua
just format     # 格式化 Lua 和 xmake 文件
just install    # 把 addon 安装到 xmake 全局目录
```

`justfile` 还提供 `format-check`、`list` 和 `clean`。测试会把 addon 安装到临时 xmake 全局目录，并把每个 fixture 工程复制到临时目录中。fixture 用例按照功能分类（`smoke` 覆盖源码包仿真、plusargs 和 filelist；`deps` 覆盖多级同工程 `add_deps()` 库 target；`packages` 覆盖多级包 `add_deps()`；`mixed` 覆盖 `add_deps()` 与 `add_packages()` 混合使用），每个用例都会在所有可用的仿真器（`iverilog`、`verilator`、`vcs`，未安装的会跳过）上运行。临时目录之外不会有任何改动。

目录结构：

```console
addon.lua                            addon 清单（set_sourcedir("src")）
src/rules/sv-devel/xmake.lua         rule("@addon/sv-devel/binary") 与 rule("@addon/sv-devel/library")
src/modules/sim.lua                  已安装 IP 包元数据、依赖收集、构建与运行
src/toolchains/vcs/xmake.lua         Synopsys VCS 工具链
src/includes/sv/xmake.lua            类型化 target 配置接口
tests/                               测试脚本与 fixture 工程（不会被安装）
```

## 已知限制

- 只支持仿真，暂不支持综合流程
- verilator 后端使用 `--binary`，因此需要可用的 C++ 工具链
- IP 源码对每个 target 各编译一次，暂无共享的 IP 编译缓存
- IP 包当前按源码安装，暂不支持预编译 IP 包安装流程
- 暂不支持 Questa / Xcelium 后端

## 许可证

Apache-2.0
