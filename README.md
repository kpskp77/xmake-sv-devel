# xmake-sv-devel

English | [简体中文](README_zh.md)

SystemVerilog package management and simulation for [xmake](https://xmake.io), implemented as a native xmake addon.

`xmake-sv-devel` teaches xmake how to build and run a simulation from SystemVerilog sources, and it treats the SystemVerilog IP you depend on as normal xmake source packages: `add_requires()` resolves, installs and locks the IP, and the addon collects its installed sources, public include directories and defines.

- two rules: `add_rules("@addon/sv-devel/binary")` builds a simulation and `add_rules("@addon/sv-devel/library")` describes an IP library project
- IP packages and local `add_deps()` library targets are compiled in automatically, no manual `add_files()` of dependency sources
- native C/C++ shared library targets, and packages that install dynamic libraries, can be loaded by VCS as DPI libraries
- backends: [Icarus Verilog](https://steveicarus.github.io/iverilog/), [Verilator](https://www.veripool.org/verilator/) (5.0+, `--binary`) and [Synopsys VCS](https://www.synopsys.com/verification/simulation/vcs.html)
- `xmake run` passes plusargs and command line arguments to the simulation
- waveform tracing profiles via `sv.trace`: `vcd` (all backends), `fst` (Verilator) and `fsdb` (VCS with Verdi PLI)
- generates a file list (`.f`) for other simulators and tools
- IP packages are ordinary xmake library projects installed from source; sources are declared explicitly in the IP project, include dirs and defines use standard target APIs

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

`ip/xmake.lua`:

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
xmake            # elaborates and builds the simulation
xmake run tb     # runs it
xmake run tb -- +EXTRA   # passes +EXTRA to the simulation
```

The IP package `svip_counter` is an ordinary xmake library project installed from source into the project's package directory through `package.tools.xmake.install`. Its public include directory and define are installed together with its explicitly declared sources, and those sources are compiled into `tb` together with `src/tb.sv`.

## IP packages

An IP package is a normal xmake source package whose source directory is a small xmake library project. The package recipe only points to the project and installs it with the standard xmake package tool:

```lua
package("svip_counter")
    set_sourcedir(path.join(os.scriptdir(), "ip"))
    on_install(function (package)
        import("package.tools.xmake").install(package)
    end)
package_end()
```

The IP library project declares its sources, headers, public include directories and public defines as a normal xmake target:

```lua
target("svip_counter")
    add_rules("@addon/sv-devel/library")
    add_files("rtl/**.sv")
    add_headerfiles("rtl/include/**.svh")
    add_includedirs("rtl/include", { public = true })
    add_defines("COUNTER_WIDTH=4", { public = true })
end
```

The library rule is installed as a header-only target and never produces a compiled library or simulation executable, but during the normal xmake build (including package installation) it runs a syntax-only check: `iverilog -tnull`, `verilator --lint-only` or `vcs -parse_only`, with a generated dummy top module. Sources are declared explicitly with `add_files()`; nothing is discovered by scanning source directories. Testbenches or other unrelated files under the IP project are ignored unless declared. The rule copies the declared files into the package installdir, preserving their paths relative to the IP project, and writes internal package metadata for the addon. During package installation xmake still runs the normal configure, build and install flow.

Only `add_includedirs(..., { public = true })`, `add_defines(..., { public = true })` and their `interface` variants are exported to consumer targets. Public include directories must be inside the IP project directory; the addon resolves them relative to the package installdir and passes them, together with the public defines and installed sources, to the simulator. The generated metadata lives under `share/sv-devel/` inside the package installdir and is an internal artifact of the addon.

IP packages can depend on other IP packages with the standard package `add_deps()`; dependencies declared by a package are installed by xmake and their metadata is collected transitively in dependency order. The IP project itself should also declare the packages it uses with the normal xmake `add_requires()` and `add_packages()`, so the syntax check sees their sources, public include directories and defines. As with any xmake source package, dependency recipes must be available from a repository (for local packages, use `add_repositories()`).

## Local library targets

A library target in the same project can be shared with `add_deps()`:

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

The binary target recursively collects the `.sv`/`.v` sources of its dependency targets which use the library rule, in dependency order, before its own sources. Public/interface include directories and defines from all dependencies are inherited by the target, matching the usual xmake `add_deps()` behavior. Circular dependencies are reported by xmake. No dependency sources need to be added to the consumer target with `add_files()`.

## DPI libraries

A simulation target can load C/C++ shared libraries as DPI libraries at runtime. The backend must be `vcs`: Icarus Verilog has no DPI support, and Verilator requires DPI C/C++ code to be compiled and linked into the simulation at build time, so using a DPI library with either backend is reported as an error.

A local shared library target is declared as a normal xmake C/C++ target and added to the simulation target with `add_deps()`:

```lua
target("dpi_lib")
    set_kind("shared")
    add_files("dpi/*.c", "dpi/*.cpp")

target("tb")
    add_rules("@addon/sv-devel/binary")
    add_files("src/tb.sv")
    add_deps("dpi_lib")
    add_values("sv.top", "tb")
    add_values("sv.simulator", "vcs")
```

The library is compiled by the normal xmake C/C++ toolchain (for example external `gcc` / `g++`) and passed to `simv` as `-sv_lib <path>`, so the SystemVerilog sources can declare the functions with `import "DPI-C"`. No special DPI rule is needed. If the C/C++ code includes `svdpi.h`, add `$VCS_HOME/include` to its include directories in the usual way.

A shared library can also be provided by a package. Its project target is another native C/C++ shared target:

```lua
target("svip_dpi")
    set_kind("shared")
    add_files("dpi/*.c", "dpi/*.cpp")
```

Consumers use it with the standard package dependency:

```lua
target("tb")
    add_rules("@addon/sv-devel/binary")
    add_files("src/tb.sv")
    add_packages("svip_dpi")
    add_values("sv.simulator", "vcs")
```

The addon discovers dynamic libraries installed by each package (under `lib/`, `bin/` or the package install directory), so a package recipe that compiles and installs a shared library directly with external `gcc` is also supported.

## Values

| value | default | description |
| --- | --- | --- |
| `sv.simulator` | `iverilog` | simulator backend: `iverilog`, `verilator` or `vcs` |
| `sv.top` | - | top module; required by verilator, optional `-s` for iverilog / `-top` for vcs |
| `sv.flags` | - | extra flags for the simulator, values can be added multiple times |
| `sv.plusargs` | - | plusargs passed to `xmake run` before the CLI arguments |
| `sv.timing` | `true` | pass `--timing` to verilator (needed for `#delays`) |
| `sv.filelist` | `true` | generate `<target>.f` in the target variant directory |
| `sv.trace` | `none` | waveform trace profile: `none`, `vcd`, `fst` or `fsdb` |
| `sv.verdi_home` | - | Verdi installation root for VCS `fsdb` tracing; falls back to `$VERDI_HOME` / `$NOVAS_HOME` |

`sv.flags` values are passed through to the selected simulator unchanged; set them conditionally in `xmake.lua` if a flag is specific to one backend.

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
    set_trace("vcd")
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
| `set_trace(profile)` | `set_values("sv.trace", profile)` |

These are target-scoped APIs, but xmake also allows them in the global scope to set project-wide defaults for all targets; a target-level call overrides the corresponding global value. The generic `add_values()` form still works and is useful when the addon API file has not been included.

```lua
target("tb")
    add_rules("@addon/sv-devel/binary")
    add_files("src/*.sv")
    add_packages("svip_counter", "uvm")
    add_values("sv.simulator", "verilator")
    add_values("sv.top", "tb")
    add_values("sv.plusargs", "+VERBOSE")
    add_values("sv.trace", "vcd")
```

Language selection uses `set_languages("v1800-2012")`; when no language is set, `v1800-2012` is used. Defines and include directories set with `add_defines()` / `add_includedirs()` on the target are passed to the simulator as well, and so are the ones exported by the IP packages.

## Waveform tracing

Set `sv.trace` (or call `set_trace`) to select a waveform trace profile:

| profile | iverilog | verilator | vcs | notes |
| --- | --- | --- | --- | --- |
| `none` (default) | yes | yes | yes | tracing disabled |
| `vcd` | yes | yes | yes | standard value change dump |
| `fst` | - | yes | - | verilator `--trace-fst` |
| `fsdb` | - | - | yes | requires Verdi PLI |

- Enabled profiles define `SV_TRACE`, plus `SV_TRACE_VCD`, `SV_TRACE_FST` or `SV_TRACE_FSDB` for the selected profile. The defines are passed to all sources and included in the file list, so testbenches can guard their dump calls with `` `ifdef ``.
- Trace is part of the build variant key: `<profile>`. As with a C++ compiler/toolchain, the simulator backend is not a variant dimension; it is selected per target. Simulator work directories, syntax check cache and file lists are placed under `<autogen>/sv/<simulator>/<profile>/`. The final simulation executable is placed in `<targetdir>/sv/<profile>/` (for example `build/linux/x86_64/release/sv/vcd/tb_trace.vvp`), so switching a target's trace profile produces a distinct artifact instead of overwriting the previous one, and targets with different trace profiles coexist.
- Verilator enables `--trace` for `vcd` and `--trace-fst` for `fst`. VCS `vcd` needs no extra flag.
- VCS `fsdb` passes `-debug_access+all` and the Verdi PLI (`-P novas.tab pli.a`). The Verdi root is read from `sv.verdi_home`, `$VERDI_HOME` or `$NOVAS_HOME`, and must contain `share/PLI/VCS/LINUX64/novas.tab` and `pli.a`. The testbench must use `$fsdbDumpfile` / `$fsdbDumpvars` (guarded by `SV_TRACE_FSDB`).
- Unsupported profiles for the selected backend are rejected while loading the target.

```lua
target("tb_trace")
    add_rules("@addon/sv-devel/binary")
    add_files("src/*.sv")
    add_values("sv.simulator", "vcs")
    add_values("sv.top", "tb")
    add_values("sv.trace", "fsdb")
end
```

## Toolchain selection

The rule sets the toolchain automatically:

- `iverilog` or `verilator` from `PATH`
- `iverilog@iverilog` / `verilator@verilator` if the target requires the package with the same name (`add_requires("iverilog")`)
- `vcs` from `PATH` (or `$VCS_HOME/bin`), using the `@addon/sv-devel/vcs` toolchain provided by the addon

If a target already declares a toolchain (`set_toolchains(...)`), the addon does not touch it.

## File list

For every target a file list is generated, which can be consumed by other simulators, linters or synthesis tools:

```console
cat build/.gens/tb/linux/x86_64/release/sv/verilator/none/tb.f
// generated by xmake-sv-devel, do not edit
+incdir+/path/to/ip/rtl/include
+define+COUNTER_WIDTH=4
/path/to/ip/rtl/counter.sv
/path/to/project/src/tb.sv
```

Disable it with `add_values("sv.filelist", false)`.

## Development

```console
just test       # or: xmake l tests/run.lua
just format     # format Lua and xmake files
just install    # install the addon into the xmake global directory
```

The `justfile` also provides `format-check`, `list` and `clean`. The tests install the addon into a temporary xmake global directory and copy every fixture project into a temporary directory. Fixture cases are organized by feature (`smoke` for package-backed simulation, plusargs and the file list; `deps` for multi-level local `add_deps()` library targets; `packages` for multi-level package `add_deps()`; `mixed` for combined `add_deps()` and `add_packages()`; `dpi` for local and packaged C/C++ DPI shared libraries; `trace` for trace profiles, trace defines and variant coexistence), and every case is run with every available simulator (`iverilog`, `verilator`, `vcs`; unavailable simulators are skipped; the `dpi` case only runs with `vcs`). Nothing outside the temporary directory is touched.

Layout:

```console
addon.lua                            the addon manifest (set_sourcedir("src"))
src/rules/sv-devel/xmake.lua         rule("@addon/sv-devel/binary") and rule("@addon/sv-devel/library")
src/modules/sim.lua                  IP package metadata, dependency collection, build and run
src/modules/sim/variant.lua          simulator/trace build variant key and directory helpers
src/toolchains/vcs/xmake.lua         the Synopsys VCS toolchain
src/includes/sv/xmake.lua            typed target configuration APIs
tests/                               test runner and fixture projects (not installed)
```

## Limitations

- only simulation is supported; synthesis flows are not
- DPI shared libraries are only supported by the `vcs` backend
- trace profile support is backend-dependent: `fst` requires verilator, `fsdb` requires VCS with Verdi PLI
- verilator support uses `--binary`, so a C++ toolchain must be available
- IP sources are compiled once per target, there is no shared IP object cache yet
- IP packages are installed from source; prebuilt IP package installation is not supported yet
- no Questa / Xcelium backends yet

## License

Apache-2.0
