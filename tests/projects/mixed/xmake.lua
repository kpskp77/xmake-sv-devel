set_project("sv-mixed")
set_version("0.1.0")

includes("@addon/sv-devel/config")

set_simulator(os.getenv("SV_TEST_SIMULATOR") or "iverilog")

package("svip_mix_dep", function()
  set_sourcedir(path.join(os.scriptdir(), "ip/mix_dep"))
  on_install(function(package)
    import("package.tools.xmake").install(package)
  end)
end)

package("svip_mix_direct", function()
  set_sourcedir(path.join(os.scriptdir(), "ip/mix_direct"))
  on_install(function(package)
    import("package.tools.xmake").install(package)
  end)
end)

add_requires("svip_mix_dep", "svip_mix_direct")

target("base", function()
  add_rules("@addon/sv-devel/library")
  add_files("rtl/base_pkg.sv")
  add_packages("svip_mix_dep")
  add_defines("BASE_MIX_DEFINE=4", { public = true })
end)

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  add_deps("base")
  add_packages("svip_mix_direct")
  set_top("tb")
end)
