set_project("svip_multi_wrapper")
set_version("0.1.0")

add_requires("svip_multi_base")

target("svip_multi_wrapper", function()
  add_rules("@addon/sv-devel/library")
  add_files("rtl/wrapper_pkg.sv")
  add_headerfiles("rtl/include/**.svh")
  add_includedirs("rtl/include", { public = true })
  add_defines("MULTI_WRAPPER_DEFINE=5", { public = true })
  add_packages("svip_multi_base")
end)
