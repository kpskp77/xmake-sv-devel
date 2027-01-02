set_project("sv-smoke")
set_version("0.1.0")

includes("@addon/sv-devel/config")

set_simulator(os.getenv("SV_TEST_SIMULATOR") or "iverilog")

package("svip_counter", function()
  set_sourcedir(path.join(os.scriptdir(), "ip"))
  on_install(function(package)
    import("package.tools.xmake").install(package)
  end)
end)

add_requires("svip_counter")

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  add_packages("svip_counter")
  set_top("tb")
end)
