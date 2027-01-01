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
-- Simulator toolchain lookup
--
-- @file        modules/sim/tools.lua

-- get the tool from the given toolchain
function tool(target, simulator, name)
  local toolchain = target:toolchain(simulator)
  if not toolchain then
    raise(
      'sv-devel: toolchain(%s) not found, please install %s or set_toolchains("%s")',
      simulator,
      simulator,
      simulator
    )
  end
  local tool = toolchain:config(name)
  if not tool or tool == "" then
    raise("sv-devel: '%s' not found, please install %s first", name, simulator)
  end
  return tool
end

-- the verilator version check, --binary requires 5.0+
function verilator_major(target, verilator)
  local major = target:data("sv.verilator.major")
  if major then return major end
  local out = try({
    function()
      return os.iorunv(verilator, { "--version" })
    end,
  })
  out = tostring(out or "")
  local version = out:match("Verilator%s+(%d+)%.(%d+)")
  major = tonumber(version) or 0
  target:data_set("sv.verilator.major", major)
  return major
end
