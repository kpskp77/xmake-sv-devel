set_project("sv-test")
set_version("0.1.0")

includes("@addon/sv-devel/config")

set_simulator(os.getenv("SV_TEST_SIMULATOR") or "iverilog")

target("tb", function()
  add_rules("@addon/sv-devel/binary")
  add_files("src/tb.sv")
  set_top("tb")
  add_tests("output", {
    filter = "^tb:",
    trim_output = true,
    plain = true,
    pass_outputs = "tb: 42",
  })
  add_tests("expected-file", {
    filter = "^tb:",
    trim_output = true,
    plain = true,
    pass_output_files = "expected.txt",
  })
  add_tests("should-fail", {
    filter = "^tb:",
    trim_output = true,
    plain = true,
    pass_outputs = "tb: 0",
    should_fail = true,
  })
end)
