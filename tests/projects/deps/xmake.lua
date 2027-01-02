set_project("sv-deps")
set_version("0.1.0")

includes("@addon/sv-devel/config")

set_simulator(os.getenv("SV_TEST_SIMULATOR") or "iverilog")

target("base", function()
  add_rules("@addon/sv-devel/library")
  add_files("rtl/base_pkg.sv")
  add_includedirs("rtl/include", { public = true })
end)

target("lib", function()
  add_rules("@addon/sv-devel/library")
  add_files("rtl/lib_pkg.sv")
  add_deps("base")
  add_defines("LIB_FROM_DEFINE=3", { public = true })
end)

target("mid", function()
  add_rules("@addon/sv-devel/library")
  add_files("rtl/mid_pkg.sv")
  add_deps("lib")
  add_defines("MID_FROM_DEFINE=4", { public = true })
end)

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  add_deps("mid")
  set_top("tb")
end)
