package("svip_multi_wrapper")

set_sourcedir(path.join(os.scriptdir(), "../../../../ip/wrapper"))
add_deps("svip_multi_base")

on_install(function(package)
  import("package.tools.xmake").install(package)
end)
