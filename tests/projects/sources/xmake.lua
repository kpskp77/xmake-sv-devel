set_project("sv-sources")
set_version("0.1.0")

package("svip_counter_sources", function()
  set_sourcedir(path.join(os.scriptdir(), "ip"))
  on_install(function(package)
    import("package.tools.xmake").install(package)
  end)
end)

add_requires("svip_counter_sources")

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  add_packages("svip_counter_sources")
  add_values("sv.top", "tb")
end)
