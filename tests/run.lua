--!A cross-platform build utility based on Lua
--
-- Licensed under the Apache License, Version 2.0 (the "License");
-- you may not use this file except in compliance with the License.
-- You may obtain a copy of the License at
--
--     http://www.apache.org/licenses/LICENSE-2.0
--
-- Unless required by applicable law or agreed to in writing, software
-- distributed under the License is distributed on an "AS IS" BASIS,
-- WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
-- See the License for the specific language governing permissions and
-- limitations under the License.
--
-- The tests of the sv addon
--
--   xmake l tests/run.lua
--   xmake l tests/run.lua -v
--
-- The tests install the addon into an isolated xmake global directory under
-- ./build and copy every test project into ./build/cases, so the user's
-- addons, packages and the addon repository are never touched. Each case's
-- source tree is refreshed on every run, while its build directory (including
-- local package installs) is kept to speed up repeated test runs.
--
-- By default only the test progress and results are printed. Use -v to also
-- stream the xmake, compiler and simulation output to stdout.
--
-- @file        tests/run.lua

local verbose = false
local scriptdir = path.absolute(os.scriptdir())
local rootdir = path.directory(scriptdir)
local projectsdir = path.join(scriptdir, "projects")

-- use ./build as the test directory, e.g. for addons, packages and cases
local tmpdir = path.join(rootdir, "build")
local globaldir = path.join(tmpdir, "global")

local function _quote(arg)
  return "'" .. tostring(arg):gsub("'", "'\\''") .. "'"
end

function _xmake(args, dir, simulator, capture)
  local envs = { XMAKE_GLOBALDIR = globaldir }
  if simulator then envs.SV_TEST_SIMULATOR = simulator end
  -- the cases live under ./build, which is inside the addon project directory,
  -- so we need `-P .` to force xmake to use the case's own xmake.lua
  local argv = {}
  if #args > 0 then
    table.insert(argv, args[1])
    table.insert(argv, "-P")
    table.insert(argv, ".")
    for i = 2, #args do
      table.insert(argv, args[i])
    end
  end
  local command = "xmake"
  for _, arg in ipairs(argv) do
    command = command .. " " .. _quote(arg)
  end
  if verbose then
    if not capture then
      local ok, errors = os.execv("sh", { "-c", command .. " 2>&1" }, { curdir = dir, envs = envs })
      if ok == nil then error("failed to run xmake: " .. tostring(errors)) end
      if ok ~= 0 then error("xmake failed with exit code " .. tostring(ok)) end
      return ""
    end
    -- keep the child output live on stdout while also capturing it for assertions
    local outfile = os.tmpfile()
    local statusfile = os.tmpfile()
    local script = "{ "
      .. command
      .. "; echo $? > "
      .. _quote(statusfile)
      .. "; } 2>&1 | tee "
      .. _quote(outfile)
    local ok, errors = os.execv("sh", { "-c", script }, { curdir = dir, envs = envs })
    local output = io.readfile(outfile) or ""
    local status = tonumber((io.readfile(statusfile) or ""):match("%d+"))
    os.rm(outfile)
    os.rm(statusfile)
    if ok == nil then error("failed to run xmake: " .. tostring(errors)) end
    if status ~= 0 then
      error("xmake failed with exit code " .. tostring(status) .. ":\n" .. output)
    end
    return output
  end
  -- sandbox os.iorunv raises on failure but without naming the failing
  -- command, so run quietly through execv with try=true and check the exit
  -- status explicitly to report which command failed
  local outfile = os.tmpfile()
  local errfile = os.tmpfile()
  local ok, errors = os.execv("xmake", argv, {
    curdir = dir,
    envs = envs,
    stdout = outfile,
    stderr = errfile,
    try = true,
  })
  local outdata = io.readfile(outfile) or ""
  local errdata = io.readfile(errfile) or ""
  os.rm(outfile)
  os.rm(errfile)
  if ok == nil then error("failed to run xmake: " .. command .. ": " .. tostring(errors)) end
  if ok ~= 0 then
    error(
      "xmake failed with exit code "
        .. tostring(ok)
        .. ": "
        .. command
        .. "\n"
        .. (errdata ~= "" and errdata or outdata)
    )
  end
  if capture then return outdata end
  return ""
end

function _prepare_case_dir(dir)
  os.mkdir(dir)
  for _, file in ipairs(os.files(path.join(dir, "*"))) do
    if path.filename(file) ~= "build" then os.tryrm(file) end
  end
  for _, subdir in ipairs(os.dirs(path.join(dir, "*"))) do
    if path.filename(subdir) ~= "build" then os.tryrm(subdir) end
  end
end

function _run_case(case, simulator)
  local label = case.name .. " (" .. simulator .. ")"
  local dir = path.join(tmpdir, "cases", case.name .. "-" .. simulator)
  print("==> %s", label)
  io.flush()

  _prepare_case_dir(dir)
  os.cp(path.join(projectsdir, case.name, "*"), dir)

  _xmake({ "f", "-y", "-c" }, dir, simulator)
  _xmake({ "build", "-y" }, dir, simulator)

  local out = _xmake({ "run", "-y", "tb" }, dir, simulator, true)
  assert(
    out:find(case.marker, 1, true),
    label .. ": the simulation did not finish successfully:\n" .. out
  )

  if case.plusargs then
    out = _xmake({ "run", "-y", "tb", "--", "+EXTRA" }, dir, simulator, true)
    assert(
      out:find(case.plusargs, 1, true),
      label .. ": the plusargs were not passed to the simulation:\n" .. out
    )
  end

  -- `xmake run -w` runs the simulation in the given working directory
  if case.workdir then
    local workdir = path.join(dir, "workdir_probe")
    os.mkdir(workdir)
    local workdir_out = _xmake({ "run", "-y", "-w", workdir, "tb" }, dir, simulator, true)
    assert(
      workdir_out:find(case.marker, 1, true),
      label .. ": the simulation did not finish in the given workdir:\n" .. workdir_out
    )
    assert(
      os.isfile(path.join(workdir, "workdir_probe.txt")),
      label .. ": the simulation did not run in the given workdir"
    )
  end

  for _, extra in ipairs(case.extra_runs or {}) do
    if not extra.simulators or extra.simulators[simulator] then
      _xmake({ "build", "-y", extra.target }, dir, simulator)
      local extra_out = _xmake({ "run", "-y", extra.target }, dir, simulator, true)
      assert(
        extra_out:find(extra.marker, 1, true),
        label .. ": " .. extra.target .. " did not finish successfully:\n" .. extra_out
      )
    end
  end

  local filelists = os.files(path.join(dir, "build", "**", "tb.f"))
  assert(#filelists > 0, label .. ": the file list was not generated")

  if case.check then case.check(dir, simulator, label) end

  print("    ok")
end

function _available(tool)
  import("lib.detect.find_tool")
  local opt = {}
  if tool == "vcs" then opt.check = "-ID" end
  local info = find_tool(tool, opt)
  return info and info.program ~= nil
end

local function _waveform_check(dir, simulator, label)
  local variants = { "none", "vcd" }
  if simulator == "verilator" then table.insert(variants, "fst") end
  for _, variant in ipairs(variants) do
    local files = os.files(path.join(dir, "build", "**", "sv", simulator, variant, "*.f"))
    assert(#files > 0, label .. ": the " .. variant .. " file list was not generated")
    local filename = "tb"
    if variant == "vcd" then
      filename = "tb_waveform"
    elseif variant == "fst" then
      filename = "tb_fst"
    end
    if simulator == "iverilog" then filename = filename .. ".vvp" end
    local artifacts = os.files(path.join(dir, "build", "**", "sv", variant, filename))
    assert(
      #artifacts > 0,
      label .. ": the " .. variant .. " simulation executable was not generated"
    )
  end
  for _, wave in ipairs({ "waveform_tb.vcd", "waveform_tb.fst" }) do
    if wave == "waveform_tb.fst" and simulator ~= "verilator" then
      -- fst is only enabled for verilator
    else
      local found = os.isfile(path.join(dir, wave))
        or #os.files(path.join(dir, "build", "**", wave)) > 0
      assert(found, label .. ": the waveform file " .. wave .. " was not generated")
    end
  end
  -- the CLI option applies when the target does not call set_waveform()
  _xmake({ "f", "-y", "--waveform=vcd" }, dir, simulator)
  _xmake({ "build", "-y", "tb" }, dir, simulator)
  local out = _xmake({ "run", "-y", "tb" }, dir, simulator, true)
  assert(
    out:find("waveform_tb: vcd", 1, true),
    label .. ": --waveform=vcd was not applied to default target:\n" .. out
  )
  -- an explicit set_waveform() overrides the CLI option
  _xmake({ "f", "-y", "--waveform=none" }, dir, simulator)
  _xmake({ "build", "-y", "tb_waveform" }, dir, simulator)
  out = _xmake({ "run", "-y", "tb_waveform" }, dir, simulator, true)
  assert(
    out:find("waveform_tb: vcd", 1, true),
    label .. ": set_waveform() did not override --waveform:\n" .. out
  )
end

local function _test_check(dir, simulator, label)
  local out = _xmake({ "test", "-y", "-v" }, dir, simulator, true)
  for _, name in ipairs({ "tb/output", "tb/expected-file", "tb/should-fail" }) do
    assert(out:find(name, 1, true), label .. ": missing test result for " .. name .. ":\n" .. out)
  end
end

function main(...)
  for _, arg in ipairs({ ... }) do
    if arg == "-v" or arg == "--verbose" then verbose = true end
  end
  os.mkdir(tmpdir)
  os.tryrm(path.join(globaldir, ".xmake", "addons"))
  print("==> install addon to %s", globaldir)
  io.flush()
  _xmake({ "addon", "--install", "-y", rootdir }, rootdir)
  print("    ok")

  local cases = {
    { name = "smoke", marker = "counter_tb: done", plusargs = "counter_tb: extra", workdir = true },
    { name = "deps", marker = "deps_tb: done" },
    { name = "packages", marker = "packages_tb: done" },
    { name = "mixed", marker = "mixed_tb: done" },
    {
      name = "mixed_native",
      marker = "mixed_native_tb: value=12 done",
      simulators = { vcs = true },
    },
    { name = "dpi", marker = "dpi_tb: done", simulators = { vcs = true } },
    { name = "test", marker = "tb: 42", check = _test_check },
    {
      name = "waveform",
      marker = "waveform_tb: none",
      extra_runs = {
        { target = "tb_waveform", marker = "waveform_tb: vcd" },
        { target = "tb_fst", marker = "waveform_tb: fst", simulators = { verilator = true } },
      },
      check = _waveform_check,
    },
  }
  local simulators = { "iverilog", "verilator", "vcs" }
  for _, case in ipairs(cases) do
    for _, simulator in ipairs(simulators) do
      if case.simulators and not case.simulators[simulator] then
        -- the simulator cannot load DPI shared libraries
      elseif _available(simulator) then
        _run_case(case, simulator)
      else
        print("==> %s (%s, skipped: not found)", case.name, simulator)
      end
    end
  end

  print("all tests passed!")
end
