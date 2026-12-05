set_project("sv-verilator")
set_version("0.1.0")

local ipdir = path.join(os.scriptdir(), "ip")

package("svip_counter")
    set_sourcedir(ipdir)
    on_install(function (package)
        os.cp(path.join(ipdir, "*"), package:installdir())
    end)
package_end()

add_requires("svip_counter")

target("tb")
    add_rules("@addon/sv/binary")
    add_files("src/tb.sv")
    add_packages("svip_counter")
    add_values("sv.backend", "verilator")
    add_values("sv.top", "tb")
