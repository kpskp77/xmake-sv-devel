set_project("sv-dpi")
set_version("0.1.0")

includes("@addon/sv-devel/config")

set_simulator(os.getenv("SV_TEST_SIMULATOR") or "vcs")

package("svip_dpi", function()
  set_sourcedir(path.join(os.scriptdir(), "dpi_pkg"))
  on_install(function(package)
    import("package.tools.xmake").install(package)
  end)
end)

package("svip_dpi_ext", function()
  set_sourcedir(path.join(os.scriptdir(), "ext_pkg"))
  on_install(function(package)
    local libdir = path.join(package:installdir(), "lib")
    os.mkdir(libdir)
    os.vrunv("gcc", { "-shared", "-fPIC", "ext.c", "-o", path.join(libdir, "libsvip_dpi_ext.so") })
  end)
end)

add_requires("svip_dpi", "svip_dpi_ext")

target("dpi_local", function()
  set_kind("shared")
  add_files("dpi/local.c", "dpi/local.cpp")
end)

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  add_deps("dpi_local")
  add_packages("svip_dpi", "svip_dpi_ext")
  set_top("tb")
end)
