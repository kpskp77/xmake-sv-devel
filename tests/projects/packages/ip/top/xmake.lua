set_project("svip_multi_top")
set_version("0.1.0")

add_requires("svip_multi_wrapper")

target("svip_multi_top", function()
  add_rules("@addon/sv-devel/library")
  add_files("rtl/top_pkg.sv")
  add_headerfiles("rtl/include/**.svh")
  add_includedirs("rtl/include", { public = true })
  add_defines("MULTI_TOP_DEFINE=7", { public = true })
  add_packages("svip_multi_wrapper")
end)
