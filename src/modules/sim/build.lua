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
-- SystemVerilog simulation build dispatch
--
-- @file        modules/sim/build.lua

local config = import("@self.sim.config", { anonymous = true })
local iverilog = import("@self.sim.iverilog", { anonymous = true })
local verilator = import("@self.sim.verilator", { anonymous = true })
local vcs = import("@self.sim.vcs", { anonymous = true })

-- get the sources for building or checking a target
local function _sources(target)
  local sources = config.sourcefiles(target)
  if #sources == 0 then
    raise(
      "sv-devel: target(%s) has no systemverilog sources, please add some .sv/.v files",
      target:name()
    )
  end
  return sources
end

-- dispatch to the selected simulator
local function _dispatch(target, batchcmds, opt, action, sources)
  local simulator = config.simulator(target)
  if simulator == "iverilog" then
    iverilog[action](target, batchcmds, opt, sources)
  elseif simulator == "vcs" then
    vcs[action](target, batchcmds, opt, sources)
  else
    verilator[action](target, batchcmds, opt, sources)
  end
end

-- build the simulation executable
function build(target, batchcmds, opt)
  local sources = _sources(target)
  config.write_filelist(target, sources)
  _dispatch(target, batchcmds, opt, "build", sources)
end

-- check the syntax of the systemverilog sources
function check(target, batchcmds, opt)
  local sources = config.sourcefiles(target)
  if #sources == 0 then return end
  _dispatch(target, batchcmds, opt, "check", sources)
end
