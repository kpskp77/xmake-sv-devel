# xmake-sv-devel

English | [简体中文](README_zh.md)

SystemVerilog package management and simulation for [xmake](https://xmake.io), implemented as a native xmake addon.

`xmake-sv-devel` teaches xmake how to build and run a simulation from SystemVerilog sources, and it treats the SystemVerilog IP you depend on as xmake packages: `add_requires()` resolves, installs and locks the IP, and the addon automatically collects its sources, include directories and defines.

- one rule: `add_rules("@addon/sv-devel/binary")`
- IP packages are compiled in automatically, no manual `add_files()` of dependency sources
- backends: [Icarus Verilog](https://steveicarus.github.io/iverilog/), [Verilator](https://www.veripool.org/verilator/) (5.0+, `--binary`) and [Synopsys VCS](https://www.synopsys.com/verification/simulation/vcs.html)
- `xmake run` passes plusargs and command line arguments to the simulation
- generates a file list (`.f`) for other simulators and tools
- IP source lists are declared by a small `sv.lua` manifest, or discovered by scanning the package

## Requirements

| tool | version |
| --- | --- |
| xmake | >= 3.1.2 (addons were introduced in 3.1.1) |
| iverilog backend | Icarus Verilog >= 11 |
| verilator backend | Verilator >= 5.0 (`--binary` and `--timing`) |
| vcs backend | Synopsys VCS (64-bit, `-full64`) |

The simulators can come from `PATH` or from xmake packages (`add_requires("iverilog")`, `add_requires("verilator")`). VCS is detected from `PATH` (or `$VCS_HOME/bin`).

## Install

```console
git clone https://github.com/kpskp77/xmake-sv-devel.git
cd xmake-sv-devel
xmake addon --install .
xmake addon --list
```

The addon is installed into the xmake global directory (`~/.xmake/addons/sv-devel`), so it can be used from any project.

To pin the addon for a project (optional, requires an addon repository), add:

```lua
add_addons("sv-devel")
```

## Quick start

`xmake.lua`:

```lua
set_project("hello-sv")
set_version("0.1.0")

add_rules("@addon/sv-devel/binary")

package("svip_counter")
    set_sourcedir(path.join(os.scriptdir(), "ip"))
    on_install(function (package)
        os.cp(path.join(os.scriptdir(), "ip", "*"), package:installdir())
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

```console
xmake            # elaborates and builds the simulation
xmake run tb     # runs it
xmake run tb -- +EXTRA   # passes +EXTRA to the simulation
```

The IP package `svip_counter` is installed into the project's package directory, its `sv.lua` manifest tells the addon which sources, include directories and defines to use, and the counter module is compiled into `tb` together with `src/tb.sv`.

## IP package convention

An IP package exposes its SystemVerilog sources by convention.

### `sv.lua` manifest

If the package installdir contains `sv.lua`, it is authoritative:

```lua
-- ip/sv.lua
return {
    -- sources, relative to the installdir
    files       = {"rtl/**.sv", "rtl/**.svh"},
    -- include directories, relative to the installdir
    includedirs = {"rtl/include"},
    -- defines exported to the consumer target
    defines     = {"COUNTER_WIDTH=4"}
}
```

`sv.lua` is data, not code: the table is loaded in the sandbox, so it must not call any function. A leading `return` and comments are both fine.

### Fallback: scan the package

If there is no `sv.lua`, the addon scans the installdir for `**.sv`, `**.v`, `**.svh` and `**.vh`, adds all source files and the directories of all header files, and skips the usual test/doc directories (`test`, `tb`, `sim`, `example`, ...) and testbench file names (`tb_*`, `*_tb.sv`, ...). The addon prints a warning, because an explicit manifest is always better.

A manifest is also the only way to export defines and additional include directories.

## Values

| value | default | description |
| --- | --- | --- |
| `sv.simulator` | `iverilog` | simulator backend: `iverilog`, `verilator` or `vcs` |
| `sv.top` | - | top module; required by verilator, optional `-s` for iverilog / `-top` for vcs |
| `sv.flags` | - | extra flags for the simulator, values can be added multiple times |
| `sv.plusargs` | - | plusargs passed to `xmake run` before the CLI arguments |
| `sv.timing` | `true` | pass `--timing` to verilator (needed for `#delays`) |
| `sv.filelist` | `true` | generate `<target>.f` in the target autogen directory |

`iverilog.flags`, `verilator.flags` and `vcs.flags` are also accepted, so flags can be set for the backend independently of `sv.simulator`.

### Typed configuration API

The `sv.*` values can also be set through a clearer target API. Include the addon API file once in `xmake.lua`, then use `set_simulator`, `set_top`, etc. inside the target:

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

| API | equivalent value |
| --- | --- |
| `set_simulator(name)` | `set_values("sv.simulator", name)` |
| `set_top(name)` | `set_values("sv.top", name)` |
| `add_plusargs(...)` | `add_values("sv.plusargs", ...)` |
| `add_svflags(...)` | `add_values("sv.flags", ...)` |
| `set_timing(enabled)` | `set_values("sv.timing", enabled)` |
| `set_filelist(enabled)` | `set_values("sv.filelist", enabled)` |

These are target-scoped APIs, but xmake also allows them in the global scope to set project-wide defaults for all targets; a target-level call overrides the corresponding global value. The generic `add_values()` form still works and is useful when the addon API file has not been included.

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

Language selection uses `set_languages("v1800-2012")`; when no language is set, `v1800-2012` is used. Defines and include directories set with `add_defines()` / `add_includedirs()` on the target are passed to the simulator as well, and so are the ones exported by the IP packages.

## Toolchain selection

The rule sets the toolchain automatically:

- `iverilog` or `verilator` from `PATH`
- `iverilog@iverilog` / `verilator@verilator` if the target requires the package with the same name (`add_requires("iverilog")`)
- `vcs` from `PATH` (or `$VCS_HOME/bin`), using the `@addon/sv-devel/vcs` toolchain provided by the addon

If a target already declares a toolchain (`set_toolchains(...)`), the addon does not touch it.

## File list

For every target a file list is generated, which can be consumed by other simulators, linters or synthesis tools:

```console
cat build/.gens/tb/linux/x86_64/release/sv/tb.f
// generated by xmake-sv-devel, do not edit
+incdir+/path/to/ip/rtl/include
+define+COUNTER_WIDTH=4
/path/to/ip/rtl/counter.sv
/path/to/project/src/tb.sv
```

Disable it with `add_values("sv.filelist", false)`.

## Development

```console
xmake l tests/run.lua
```

The tests install the addon into a temporary xmake global directory, copy every fixture project into a temporary directory, and check all backends (unavailable simulators are skipped), the manifest, the fallback scan, plusargs and the file list. Nothing outside the temporary directory is touched.

Layout:

```console
addon.lua                            the addon manifest (set_sourcedir("src"))
src/rules/sv-devel/xmake.lua         the rule("@addon/sv-devel/binary")
src/modules/sv-devel/manifest.lua    sv.lua loading and fallback scan
src/modules/sv-devel/sim.lua         dependency collection, build and run
src/toolchains/vcs/xmake.lua         the Synopsys VCS toolchain
src/includes/sv/xmake.lua            typed target configuration APIs
tests/                               test runner and fixture projects (not installed)
```

## Limitations

- only simulation is supported; synthesis flows are not
- verilator support uses `--binary`, so a C++ toolchain must be available
- IP sources are compiled once per target, there is no shared IP object cache yet
- only packages added directly to the target are scanned, transitive package dependencies are not yet
- no Questa / Xcelium backends yet

## License

Apache-2.0
