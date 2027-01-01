set_project("svip_counter_sources")
set_version("0.1.0")

target("svip_counter_sources", function()
  add_rules("@addon/sv-devel/library")
  add_files("rtl/**.sv")
end)
