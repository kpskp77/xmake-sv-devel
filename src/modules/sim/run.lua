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
-- SystemVerilog simulation execution
--
-- @file        modules/sim/run.lua

import("core.base.option")
import("devel.debugger")
import("private.action.run.runenvs")

local config = import("@self.sim.config", { anonymous = true })
local tools = import("@self.sim.tools", { anonymous = true })

-- build the program and argv used to run the simulation executable
function command(target, runargs)
  local targetfile = config.absolute(target:targetfile())
  if not os.isfile(targetfile) then
    raise("sv-devel: %s not found, please run `xmake build %s` first", targetfile, target:name())
  end

  local args = {}
  if config.simulator(target) == "vcs" then
    -- load the dependent C/C++ shared libraries as DPI libraries
    for _, lib in ipairs(config.dpilibs(target)) do
      table.insert(args, "-sv_lib")
      table.insert(args, path.join(path.directory(lib), path.basename(lib)))
    end
  end
  table.join2(args, config.values(target, "plusargs"))
  table.join2(args, table.wrap(runargs))

  if config.simulator(target) == "iverilog" then
    local vvp = tools.tool(target, "iverilog", "vvp")
    return vvp, table.join2({ "-n", targetfile }, args)
  end
  return targetfile, args
end

-- run the simulation executable, matching xmake's native binary run behavior:
-- workdir (-w/set_rundir), runenvs, --detach and --debug are all honored
function run(target)
  local program, argv = command(target, option.get("arguments") or target:get("runargs"))
  local rundir = target:rundir()
  local addenvs, setenvs = runenvs.make(target)
  if option.get("debug") then
    debugger.run(program, argv, { curdir = rundir, addenvs = addenvs, setenvs = setenvs })
  else
    os.execv(program, argv, {
      curdir = rundir,
      detach = option.get("detach"),
      addenvs = addenvs,
      setenvs = setenvs,
    })
  end
end

-- run the simulation executable with capture options (used by xmake test)
function exec(target, runargs, opt)
  local program, argv = command(target, runargs)
  return os.execv(program, argv, opt)
end
