package("svip_multi_top")

set_sourcedir(path.join(os.scriptdir(), "../../../../ip/top"))
add_deps("svip_multi_wrapper")

on_install(function(package)
  import("package.tools.xmake").install(package)
end)
