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

local config = import("@self.sim.config", { anonymous = true })
local tools = import("@self.sim.tools", { anonymous = true })

-- run the simulation executable
function run(target)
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
  table.join2(args, config.values(target, "sv.plusargs"))
  table.join2(args, table.wrap(option.get("arguments") or target:get("runargs")))

  if config.simulator(target) == "iverilog" then
    local vvp = tools.tool(target, "iverilog", "vvp")
    os.execv(vvp, table.join2({ "-n", targetfile }, args))
  else
    os.execv(targetfile, args)
  end
end
