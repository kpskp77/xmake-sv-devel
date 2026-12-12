set_project("sv-scan")
set_version("0.1.0")

-- this ip package has no sv.lua, the addon scans it for sources
local ipdir = path.join(os.scriptdir(), "ip")

package("svip_counter_scan", function()
  set_sourcedir(ipdir)
  on_install(function(package)
    os.cp(path.join(ipdir, "*"), package:installdir())
  end)
end)

add_requires("svip_counter_scan")

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  add_packages("svip_counter_scan")
  add_values("sv.top", "tb")
end)
