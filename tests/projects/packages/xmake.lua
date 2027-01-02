set_project("sv-packages")
set_version("0.1.0")

includes("@addon/sv-devel/config")

set_simulator(os.getenv("SV_TEST_SIMULATOR") or "iverilog")

add_repositories("sv-packages repo", { rootdir = os.scriptdir() })

add_requires("svip_multi_top")

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  add_packages("svip_multi_top")
  set_top("tb")
end)
