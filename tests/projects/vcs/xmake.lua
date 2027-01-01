set_project("sv-vcs")
set_version("0.1.0")

includes("@addon/sv-devel/sv")

-- configure the simulator globally, this applies to all targets
set_simulator("vcs")

local ipdir = path.join(os.scriptdir(), "ip")

package("svip_counter", function()
  set_sourcedir(ipdir)
  on_install(function(package)
    os.cp(path.join(ipdir, "*"), package:installdir())
  end)
end)

add_requires("svip_counter")

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  add_packages("svip_counter")
  set_top("tb")
end)
