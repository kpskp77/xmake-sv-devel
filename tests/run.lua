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
--
-- The tests install the addon into an isolated xmake global directory under
-- ./build and copy every test project into ./build/cases, so the user's
-- addons, packages and the addon repository are never touched.
--
-- @file        tests/run.lua

local scriptdir = path.absolute(os.scriptdir())
local rootdir = path.directory(scriptdir)
local projectsdir = path.join(scriptdir, "projects")

-- use ./build as the test directory, e.g. for addons, packages and cases
local tmpdir = path.join(rootdir, "build")
local globaldir = path.join(tmpdir, "global")

function _xmake(args, dir)
  local envs = { XMAKE_GLOBALDIR = globaldir }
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
  return os.iorunv("xmake", argv, { curdir = dir, envs = envs })
end

function _run_case(case)
  local dir = path.join(tmpdir, "cases", case.name)
  print("==> %s", case.name)

  os.mkdir(dir)
  os.cp(path.join(projectsdir, case.name, "*"), dir)

  _xmake({ "f", "-y", "-c" }, dir)
  _xmake({ "build", "-y" }, dir)

  local out = _xmake({ "run", "-y", "tb" }, dir)
  assert(
    out:find("counter_tb: done", 1, true),
    case.name .. ": the simulation did not finish successfully:\n" .. out
  )

  if case.plusargs then
    out = _xmake({ "run", "-y", "tb", "--", "+EXTRA" }, dir)
    assert(
      out:find("counter_tb: extra", 1, true),
      case.name .. ": the plusargs were not passed to the simulation:\n" .. out
    )
  end

  local filelists = os.files(path.join(dir, "build", "**", "tb.f"))
  assert(#filelists > 0, case.name .. ": the file list was not generated")

  print("    ok")
end

function _available(tool)
  import("lib.detect.find_tool")
  local opt = {}
  if tool == "vcs" then opt.check = "-ID" end
  local info = find_tool(tool, opt)
  return info and info.program ~= nil
end

function main()
  os.tryrm(tmpdir)
  print("==> install addon to %s", globaldir)
  _xmake({ "addon", "--install", "-y", rootdir }, rootdir)
  print("    ok")

  local cases = {
    { name = "basic", plusargs = true, tool = "iverilog" },
    { name = "verilator", plusargs = true, tool = "verilator" },
    { name = "vcs", plusargs = true, tool = "vcs" },
    { name = "sources", plusargs = false, tool = "iverilog" },
  }
  for _, case in ipairs(cases) do
    if _available(case.tool) then
      _run_case(case)
    else
      print("==> %s (skipped: %s not found)", case.name, case.tool)
    end
  end

  print("all tests passed!")
end
