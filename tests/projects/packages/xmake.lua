set_project("sv-packages")
set_version("0.1.0")

includes("@addon/sv-devel/sv")

set_simulator(os.getenv("SV_TEST_SIMULATOR") or "iverilog")

package("svip_multi_base", function()
  set_sourcedir(path.join(os.scriptdir(), "ip/base"))
  on_install(function(package)
    import("package.tools.xmake").install(package)
  end)
end)

package("svip_multi_wrapper", function()
  set_sourcedir(path.join(os.scriptdir(), "ip/wrapper"))
  add_deps("svip_multi_base")
  on_install(function(package)
    import("package.tools.xmake").install(package)
  end)
end)

package("svip_multi_top", function()
  set_sourcedir(path.join(os.scriptdir(), "ip/top"))
  add_deps("svip_multi_wrapper")
  on_install(function(package)
    import("package.tools.xmake").install(package)
  end)
end)

add_requires("svip_multi_top")

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  add_packages("svip_multi_top")
  set_top("tb")
end)
