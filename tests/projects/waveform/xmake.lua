set_project("sv-waveform")
set_version("0.1.0")

includes("@addon/sv-devel/config")

local simulator = os.getenv("SV_TEST_SIMULATOR") or "iverilog"
set_simulator(simulator)

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  set_top("tb")
end)

target("tb_waveform", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  set_top("tb")
  set_waveform("vcd")
  -- untyped sv.* values are no longer supported and must be ignored
  add_values("sv.top", "ignored")
  add_values("sv.waveform", "fst")
end)

if simulator == "verilator" then
  target("tb_fst", function()
    add_rules("@addon/sv-devel/binary")
    add_files("src/tb.sv")
    set_top("tb")
    set_waveform("fst")
  end)
end
