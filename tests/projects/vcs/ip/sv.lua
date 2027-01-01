-- the systemverilog manifest of the counter ip
return {
  files = { "rtl/**.sv", "rtl/**.svh" },
  includedirs = { "rtl/include" },
  defines = { "COUNTER_WIDTH=4" },
}
