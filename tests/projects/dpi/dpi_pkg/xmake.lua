set_project("svip_dpi")
set_version("0.1.0")

target("svip_dpi", function()
  set_kind("shared")
  add_files("dpi/offer.cpp")
end)
