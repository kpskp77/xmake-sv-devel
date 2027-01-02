# xmake-sv-devel

[English](README.md) | 简体中文

基于 [xmake](https://xmake.io) 原生 addon 插件机制实现的 SystemVerilog 包管理与仿真构建。

`xmake-sv-devel` 让 xmake 能够直接构建并运行 SystemVerilog 仿真，同时把所依赖的 SystemVerilog IP 当作普通的 xmake 源码包来管理：`add_requires()` 负责解析、安装和锁定 IP，addon 收集该 IP 安装后的源码、公开 include 目录和宏定义。

- 两条规则：`add_rules("@addon/sv-devel/binary")` 构建仿真，`add_rules("@addon/sv-devel/library")` 描述 IP 库工程
- IP 包和同工程的 `add_deps()` 库 target 源码会自动参与编译，无需手动 `add_files()` 依赖源码
- 原生 C/C++ 动态库 target 以及提供动态库的包可以由 VCS 作为 DPI 动态库加载；C/C++ 依赖复用 xmake 原生的依赖解析
- 同一个包可以同时包含 SystemVerilog 库 target 和普通 C/C++ target：addon 收集 SystemVerilog 元数据，C/C++ 部分交给 xmake 原生解析
- 后端支持 [Icarus Verilog](https://steveicarus.github.io/iverilog/)、[Verilator](https://www.veripool.org/verilator/)（5.0+，`--binary`）与 [Synopsys VCS](https://www.synopsys.com/verification/simulation/vcs.html)
- `xmake run` 会把 plusargs 和命令行参数传给仿真，其余行为与原生 binary target 一致：`-w/--workdir`、`set_rundir()`、`add_runenvs()`/`set_runenvs()`、`--detach` 与 `--debug` 均照常工作
- `xmake test` 复用同一条运行命令执行仿真测试，并支持输出、日志文件与 stderr 断言
- 通过 `set_waveform()` 支持波形 profile：`vcd`（全部后端）、`fst`（Verilator）与 `fsdb`（VCS + Verdi PLI）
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

includes("@addon/sv-devel/config")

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
    set_top("tb")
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
xmake run -w . tb        # 在指定工作目录下运行仿真
```

`xmake run` 遵循 xmake 原生 binary 的运行语义：工作目录默认为仿真可执行文件所在目录，可用 `-w/--workdir` 或 `set_rundir()` 修改；`add_runenvs()`/`set_runenvs()` 会被应用；`--detach`/`-d` 也照常支持。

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

当前阶段该库规则按 header-only target 安装，不会产出编译后的库或仿真可执行文件，也不会执行语法检查或要求安装仿真器。源码通过 `add_files()` 显式声明，不会通过扫描源码目录发现文件；IP 工程下未声明的测试平台或其他无关文件不会被处理。该规则会把声明的文件复制到包安装目录，保持相对于 IP 工程的路径不变，同时为 addon 写入内部包元数据；`xmake uninstall` 会将这些文件和元数据一并移除。安装包时 xmake 仍会执行标准的 configure、build 和 install 流程。

只有 `add_includedirs(..., { public = true })`、`add_defines(..., { public = true })` 以及对应的 `interface` 形式会导出给使用该包的目标。公开 include 目录必须位于 IP 工程目录内；addon 会把它们解析为相对于包安装目录的路径，并与公开宏定义和已安装源码一起传给仿真器。生成的元数据位于包安装目录下的 `share/sv-devel/`，属于 addon 的内部产物。

IP 包可以通过标准包 `add_deps()` 依赖其他 IP 包；xmake 会安装这些依赖，addon 会按依赖顺序递归收集它们的元数据并提供给使用方 target。IP 工程自身也应使用标准的 `add_requires()` 和 `add_packages()` 声明它使用的包，让 xmake 能解析这些包并将它们关联到库 target。与其他 xmake 源码包一样，依赖包的 recipe 必须能从某个仓库获取（本地包可通过 `add_repositories()` 注册）。

## 同工程的库 target

同一工程中的库 target 可以通过 `add_deps()` 共享：

```lua
includes("@addon/sv-devel/config")

target("counter")
    add_rules("@addon/sv-devel/library")
    add_files("rtl/counter.sv")
    add_includedirs("rtl/include", { public = true })
    add_defines("COUNTER_WIDTH=4", { public = true })

target("tb")
    add_rules("@addon/sv-devel/binary")
    add_files("src/tb.sv")
    add_deps("counter")
    set_top("tb")
```

binary target 会按依赖顺序递归收集使用 library 规则的依赖 target 的 `.sv`/`.v` 源码，并放在自身源码之前编译。所有依赖的公开/interface include 目录和宏定义都会按标准 xmake `add_deps()` 语义继承。循环依赖由 xmake 报错。无需再通过 `add_files()` 手动把依赖源码添加到使用方 target。

## DPI 动态库

仿真 target 可以在运行时加载 C/C++ 动态库作为 DPI 动态库。该功能只支持 `vcs` 后端：Icarus Verilog 不支持 DPI，而 Verilator 需要在构建阶段把 DPI C/C++ 代码一起编译链接进仿真程序，因此在这两个后端上使用 DPI 动态库会直接报错。

同工程的动态库 target 按普通 xmake C/C++ target 声明，并通过 `add_deps()` 添加到仿真 target：

```lua
includes("@addon/sv-devel/config")

target("dpi_lib")
    set_kind("shared")
    add_files("dpi/*.c", "dpi/*.cpp")

target("tb")
    add_rules("@addon/sv-devel/binary")
    add_files("src/tb.sv")
    add_deps("dpi_lib")
    set_top("tb")
    set_simulator("vcs")
```

动态库由普通 xmake C/C++ 工具链（例如外部 `gcc` / `g++`）编译，并以 `-sv_lib <path>` 的形式传给 `simv`，因此 SystemVerilog 源码可以直接用 `import "DPI-C"` 声明其中的函数，不需要专门的 DPI 规则。如果 C/C++ 代码需要包含 `svdpi.h`，按通常方式把 `$VCS_HOME/include` 加入 include 目录即可。

动态库也可以由包提供，其工程 target 同样是原生的 C/C++ 动态库 target：

```lua
target("svip_dpi")
    set_kind("shared")
    add_files("dpi/*.c", "dpi/*.cpp")
```

使用方通过标准包依赖引入：

```lua
includes("@addon/sv-devel/config")

target("tb")
    add_rules("@addon/sv-devel/binary")
    add_files("src/tb.sv")
    add_packages("svip_dpi")
    set_top("tb")
    set_simulator("vcs")
```

仿真 target 的 C/C++ 依赖复用 xmake 原生依赖解析，不再扫描包安装目录。addon 通过 `target:get_from()` 读取已解析的 C/C++ 包和 target 配置（`links`、`linkdirs`、`libfiles`、`includedirs`、`defines` 等），并用与 xmake 一致的 shared 优先规则把 link name 解析为库文件；不属于已解析依赖的无关 `.so` 不会被加载。同一个包可以同时包含 `@addon/sv-devel/library` target 和普通 C/C++ target：SystemVerilog 元数据提供源码、include 目录和宏定义，C/C++ target 则按普通 xmake 依赖解析。包的 `on_install` 中直接调用外部 `gcc` 编译并安装动态库的方式仍然支持，因为该库会由 xmake 的包解析发现。

DPI 动态库必须是动态库：VCS 在运行时通过 `-sv_lib` 加载，无法加载静态库。如果使用 VCS 的仿真 target 解析到静态 C/C++ 库依赖，会在配置阶段报错并提示改用动态库。`xmake run` 和 `xmake test` 除了继承 xmake 包的 runenv 外，还会把已解析动态库所在目录加入 `LD_LIBRARY_PATH` / `DYLD_LIBRARY_PATH`（Windows 上为 `PATH`），以便运行时找到传递依赖的动态库。

## 配置 API

在 `xmake.lua` 中引入一次 addon 接口文件，然后使用类型化的 target 接口配置：

```lua
includes("@addon/sv-devel/config")

target("tb")
    add_rules("@addon/sv-devel/binary")
    add_files("src/*.sv")
    add_packages("svip_counter")
    set_simulator("vcs")
    set_top("tb")
    add_plusargs("+VERBOSE")
    add_svflags("-debug_access+all")
    set_timing(true)
    set_filelist(true)
    set_waveform("vcd")
end
```

| 接口 | 默认值 | 说明 |
| --- | --- | --- |
| `set_simulator(name)` | `iverilog` | 仿真后端：`iverilog`、`verilator` 或 `vcs` |
| `set_top(name)` | - | 顶层模块；verilator 必需，iverilog 可选（`-s`），vcs 可选（`-top`） |
| `add_svflags(...)` | - | 传给仿真器的额外参数，可多次添加 |
| `add_plusargs(...)` | - | `xmake run` 时传给仿真的 plusargs（在命令行参数之前） |
| `set_timing(enabled)` | `true` | 给 verilator 传 `--timing`（仿真 `#delay` 必需） |
| `set_filelist(enabled)` | `true` | 在 target 的 variant 目录生成 `<target>.f` |
| `set_waveform(profile)` | `none` | 波形 profile：`none`、`vcd`、`fst` 或 `fsdb` |

`add_svflags()` 会原样传给所选仿真器；后端专用参数可以在 `xmake.lua` 中按条件设置。

这些接口属于 target 作用域，但 xmake 也允许在全局作用域中调用它们，为所有 target 设置项目级默认值；同一配置项在 target 中的设置会覆盖全局设置。

addon 还声明了 xmake 选项 `waveform`（不带 `sv_` 前缀），用于未调用 `set_waveform()` 的 target 的默认值：

```console
xmake f --waveform=vcd
```

优先级为 `set_waveform()` > `--waveform` > `none`。

语言版本使用 `set_languages("v1800-2012")`；未设置时默认使用 `v1800-2012`。target 上通过 `add_defines()` / `add_includedirs()` 设置的宏和 include 目录同样会传给仿真器，IP 包导出的也会一并传入。

## 仿真测试

使用 `@addon/sv-devel/binary` 规则的 target 支持 xmake 原生的 `add_tests()`。每个测试都通过和 `xmake run` 相同的命令运行仿真可执行文件，因此 `runargs`、`runenvs`、plusargs 和 DPI 动态库参数都保持一致；xmake 原生的 `should_fail`、`pass_outputs`、`fail_outputs`、`pass_output_files`、`fail_output_files`、`plain`、`trim_output`、`run_timeout`、`realtime_output` 等选项按 xmake 文档工作。

addon 额外提供三个针对仿真器输出的选项：

| 选项 | 说明 |
| --- | --- |
| `filter` | 匹配输出前只保留匹配该 Lua 模式的标准输出行 |
| `output_file` | 与日志文件（相对于 target 运行目录）而不是 stdout 比较 |
| `stderr_filter` | 匹配前只保留匹配该 Lua 模式的标准错误行 |

同时支持 `pass_stderr_outputs`、`fail_stderr_outputs`、`pass_stderr_files`、`fail_stderr_files` 四个标准错误捕获选项。同一 target 的测试共享运行目录，因此多个测试都通过仿真器参数（例如 VCS 的 `-l`）写日志时，请为每个测试指定独立的 `runargs = { "-l", "sim-<name>.log", ... }` 和 `output_file`。

```lua
target("tb")
    add_rules("@addon/sv-devel/binary")
    add_files("src/*.sv")
    set_top("tb")
    add_tests("smoke", {
        runargs = { "+scenario=smoke" },
        filter = "^tb:",
        plain = true,
        trim_output = true,
        pass_outputs = [[
tb: 42
tb: done]],
    })
    add_tests("log-file", {
        runargs = { "-l", "sim-log.log", "+scenario=log" },
        output_file = "sim-log.log",
        filter = "^\[",
        plain = true,
        trim_output = true,
        pass_outputs = "[           0 ps][tb][info] hello",
    })
end
```

```console
xmake test
xmake test -v           # 同时显示仿真输出
```

## 波形 profile

通过 `set_waveform()` 选择波形 profile：

| profile | iverilog | verilator | vcs | 说明 |
| --- | --- | --- | --- | --- |
| `none`（默认） | 支持 | 支持 | 支持 | 不开启波形 dump |
| `vcd` | 支持 | 支持 | 支持 | 标准值变化转储 |
| `fst` | - | 支持 | - | verilator `--trace-fst` |
| `fsdb` | - | - | 支持 | 需要 Verdi PLI |

- 启用 profile 时会自动定义 `SV_WAVEFORM`，以及对应的 `SV_WAVEFORM_VCD`、`SV_WAVEFORM_FST` 或 `SV_WAVEFORM_FSDB`。这些宏会传给所有源码并写入 filelist，testbench 可以用 `` `ifdef `` 包住 dump 调用。
- 波形 profile 会参与构建 variant key：`<profile>`。与 C++ 编译器/工具链类似，仿真器后端不是 variant 维度，而是每个 target 单独选择的配置。仿真器工作目录和 filelist 放在 `<autogen>/sv/<simulator>/<profile>/` 下，最终仿真可执行文件放在 `<targetdir>/sv/<profile>/`（例如 `build/linux/x86_64/release/sv/vcd/tb_waveform.vvp`），因此切换同一个 target 的波形 profile 会产出不同的构建产物而不会覆盖旧文件，不同波形 profile 的 target 也可以共存。
- Verilator 在 `vcd` 下传 `--trace`，在 `fst` 下传 `--trace-fst`；VCS 的 `vcd` 不需要额外参数。
- VCS 的 `fsdb` 会传 `-debug_access+all` 以及 Verdi PLI（`-P novas.tab pli.a`）。Verdi 根目录按 `$VERDI_HOME`、`$NOVAS_HOME` 的顺序读取，目录下需要存在 `share/PLI/VCS/LINUX64/novas.tab` 和 `pli.a`。testbench 需要用 `$fsdbDumpfile` / `$fsdbDumpvars`（可用 `SV_WAVEFORM_FSDB` 保护）。
- 所选后端不支持的 profile 会在加载 target 时报错。

```lua
includes("@addon/sv-devel/config")

target("tb_waveform")
    add_rules("@addon/sv-devel/binary")
    add_files("src/*.sv")
    set_simulator("vcs")
    set_top("tb")
    set_waveform("fsdb")
end
```

## 工具链选择

规则会自动选择工具链：

- 来自 `PATH` 的 `iverilog` / `verilator`
- 如果 target 依赖了同名包（`add_requires("iverilog")`），则使用 `iverilog@iverilog` / `verilator@verilator`
- 来自 `PATH`（或 `$VCS_HOME/bin`）的 `vcs`，使用 addon 提供的 `@addon/sv-devel/vcs` 工具链

如果 target 已经通过 `set_toolchains(...)` 指定了工具链，addon 不会覆盖。

## Filelist

每个 target 都会生成 filelist，可以交给其他仿真器、lint 或综合工具使用：

```console
cat build/.gens/tb/linux/x86_64/release/sv/verilator/none/tb.f
// generated by xmake-sv-devel, do not edit
+incdir+/path/to/ip/rtl/include
+define+COUNTER_WIDTH=4
/path/to/ip/rtl/counter.sv
/path/to/project/src/tb.sv
```

可以通过 `set_filelist(false)` 关闭。

## 开发

```console
just test       # 或者：xmake l tests/run.lua
just format     # 格式化 Lua 和 xmake 文件
just install    # 把 addon 安装到 xmake 全局目录
```

`justfile` 还提供 `format-check`、`list` 和 `clean`。测试会把 addon 安装到临时 xmake 全局目录，并把每个 fixture 工程复制到临时目录中。fixture 用例按照功能分类（`smoke` 覆盖源码包仿真、plusargs 和 filelist；`deps` 覆盖多级同工程 `add_deps()` 库 target；`packages` 覆盖多级包 `add_deps()`；`mixed` 覆盖 `add_deps()` 与 `add_packages()` 混合使用；`mixed_native` 覆盖同时包含 SystemVerilog 与 C/C++ target 的包；`dpi` 覆盖本地与包形式的 C/C++ DPI 动态库；`waveform` 覆盖波形 profile、波形宏与 variant 共存），每个用例都会在所有可用的仿真器（`iverilog`、`verilator`、`vcs`，未安装的会跳过；`dpi` 用例只在 `vcs` 上运行）上运行。临时目录之外不会有任何改动。

目录结构：

```console
addon.lua                            addon 清单（set_sourcedir("src")）
src/rules/sv-devel/xmake.lua         rule("@addon/sv-devel/binary") 与 rule("@addon/sv-devel/library")
src/modules/sim.lua                  已安装 IP 包元数据、依赖收集、构建与运行
src/modules/sim/run.lua              仿真命令构造与 `xmake run` 执行
src/modules/sim/test.lua             target 的 `xmake test` 运行器
src/modules/sim/variant.lua          仿真器/waveform 构建 variant key 与目录辅助函数
src/toolchains/vcs/xmake.lua         Synopsys VCS 工具链
src/includes/config/xmake.lua            类型化 target 配置接口
tests/                               测试脚本与 fixture 工程（不会被安装）
```

## 已知限制

- 只支持仿真，暂不支持综合流程
- DPI 动态库目前仅支持 `vcs` 后端
- VCS 的 DPI 依赖必须是动态库，静态 C/C++ 库依赖会报错
- 波形 profile 支持取决于后端：`fst` 需要 verilator，`fsdb` 需要带 Verdi PLI 的 VCS
- verilator 后端使用 `--binary`，因此需要可用的 C++ 工具链
- IP 源码对每个 target 各编译一次，暂无共享的 IP 编译缓存
- IP 包当前按源码安装，暂不支持预编译 IP 包安装流程
- 暂不支持 Questa / Xcelium 后端

## 许可证

Apache-2.0
