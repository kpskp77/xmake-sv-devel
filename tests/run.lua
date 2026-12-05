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
-- The tests install the addon into a temporary xmake global directory and copy
-- every test project into a temporary directory, so the user's addons,
-- packages and the addon repository are never touched.
--
-- @file        tests/run.lua

local scriptdir = os.scriptdir()
local rootdir = path.directory(scriptdir)
local projectsdir = path.join(scriptdir, "projects")

-- use an isolated global dir, e.g. for addons and packages
local tmpdir = path.join(os.tmpdir(), "xmake-sv-test", tostring(os.time()) .. "-" .. tostring(math.random(100000)))
local globaldir = path.join(tmpdir, "global")

function _xmake(args, dir)
    local envs = {XMAKE_GLOBALDIR = globaldir}
    return os.iorunv("xmake", args, {curdir = dir, envs = envs})
end

function _run_case(case)
    local dir = path.join(tmpdir, "cases", case.name)
    print("==> %s", case.name)

    os.mkdir(dir)
    os.cp(path.join(projectsdir, case.name, "*"), dir)

    _xmake({"f", "-y", "-c"}, dir)
    _xmake({"build", "-y"}, dir)

    local out = _xmake({"run", "-y", "tb"}, dir)
    assert(out:find("counter_tb: done", 1, true), case.name .. ": the simulation did not finish successfully:\n" .. out)

    if case.plusargs then
        out = _xmake({"run", "-y", "tb", "--", "+EXTRA"}, dir)
        assert(out:find("counter_tb: extra", 1, true), case.name .. ": the plusargs were not passed to the simulation:\n" .. out)
    end

    local filelists = os.files(path.join(dir, "build", "**", "tb.f"))
    assert(#filelists > 0, case.name .. ": the file list was not generated")

    print("    ok")
end

function main()
    os.tryrm(tmpdir)
    print("==> install addon to %s", globaldir)
    _xmake({"addon", "--install", "-y", rootdir}, rootdir)
    print("    ok")

    local cases = {
        {name = "basic", plusargs = true},
        {name = "verilator", plusargs = true},
        {name = "scan", plusargs = false}
    }
    for _, case in ipairs(cases) do
        _run_case(case)
    end

    os.tryrm(tmpdir)
    print("all tests passed!")
end
