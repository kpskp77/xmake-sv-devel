set_project("sv-trace")
set_version("0.1.0")

includes("@addon/sv-devel/sv")

local simulator = os.getenv("SV_TEST_SIMULATOR") or "iverilog"
set_simulator(simulator)

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  set_top("tb")
end)

target("tb_trace", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  set_top("tb")
  set_trace("vcd")
  -- untyped sv.* values are no longer supported and must be ignored
  add_values("sv.top", "ignored")
  add_values("sv.trace", "fst")
end)

if simulator == "verilator" then
  target("tb_fst", function()
    add_rules("@addon/sv-devel/binary")
    add_files("src/tb.sv")
    set_top("tb")
    set_trace("fst")
  end)
end
