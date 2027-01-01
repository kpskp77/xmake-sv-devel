package("svip_multi_base")

set_sourcedir(path.join(os.scriptdir(), "../../../../ip/base"))

on_install(function(package)
  import("package.tools.xmake").install(package)
end)
