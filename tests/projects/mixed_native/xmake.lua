set_project("sv-mixed-native")
set_version("0.1.0")

includes("@addon/sv-devel/config")

set_simulator(os.getenv("SV_TEST_SIMULATOR") or "vcs")

package("svip_native_mix", function()
  set_sourcedir(path.join(os.scriptdir(), "ip/native_mix"))
  on_install(function(package)
    import("package.tools.xmake").install(package)
    -- this file must not be treated as a DPI library
    local plugindir = path.join(package:installdir(), "lib", "private")
    os.mkdir(plugindir)
    io.writefile(path.join(plugindir, "ignored.so"), "not a shared library")
  end)
end)

add_requires("svip_native_mix")

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  add_packages("svip_native_mix")
  set_top("tb")
end)
