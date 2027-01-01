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
-- SystemVerilog local dependency collection
--
-- @file        modules/sim/dependencies.lua

import("core.base.hashset")

local config = import("@self.sim.config", { anonymous = true })
local metadata = import("@self.sim.metadata", { anonymous = true })
local packages = import("@self.sim.packages", { anonymous = true })

-- collect the public values of the given name from all dependency targets
local function _dependency_values(target, name)
  local values = {}
  local seen = hashset.new()
  for _, dep in ipairs(target:orderdeps()) do
    for _, value in ipairs(table.wrap(dep:get(name, { interface = true }))) do
      if value ~= nil then
        local key = tostring(value)
        if not seen:has(key) then
          seen:insert(key)
          table.insert(values, value)
        end
      end
    end
  end
  return values
end

-- collect the sources and public values of local library dependencies
function after_load(target)
  packages.add_ip_packages(target)

  local files = {}
  local seen = hashset.new()
  local function add(file)
    local key = file:lower()
    if not seen:has(key) then
      seen:insert(key)
      table.insert(files, file)
    end
  end
  for _, dep in ipairs(target:orderdeps()) do
    if dep:data("sv.library") then
      local sources = {}
      for _, sourcebatch in pairs(dep:sourcebatches()) do
        for _, file in ipairs(table.wrap(sourcebatch.sourcefiles)) do
          if metadata.is_source(file) then table.insert(sources, file) end
        end
      end
      table.sort(sources)
      for _, file in ipairs(sources) do
        add(file)
      end
    end
  end
  target:data_set("sv.depfiles", files)

  local incdirs = {}
  local dirseen = hashset.new()
  for _, name in ipairs({ "includedirs", "sysincludedirs" }) do
    for _, dir in ipairs(_dependency_values(target, name)) do
      if not dirseen:has(dir) then
        dirseen:insert(dir)
        table.insert(incdirs, dir)
      end
    end
  end
  target:data_set("sv.depincdirs", incdirs)
  target:data_set("sv.depdefines", _dependency_values(target, "defines"))

  -- collect the C/C++ shared libraries to load as DPI libraries: the ones
  -- installed by packages and the local shared dependency targets
  local dpilibs = {}
  local libseen = hashset.new()
  local function add_dpilib(file)
    if not file then return end
    local absolute = config.absolute(file)
    local key = absolute:lower()
    if not libseen:has(key) then
      libseen:insert(key)
      table.insert(dpilibs, absolute)
    end
  end
  for _, file in ipairs(target:data("sv.ipdpilibs") or {}) do
    add_dpilib(file)
  end
  for _, dep in ipairs(target:orderdeps()) do
    if not dep:data("sv.library") and dep:kind() == "shared" then add_dpilib(dep:targetfile()) end
  end
  target:data_set("sv.dpilibs", dpilibs)

  -- only vcs supports loading prebuilt DPI shared libraries at simulation time
  if not target:data("sv.library") and #dpilibs > 0 then
    local simulator = config.simulator(target)
    if simulator ~= "vcs" then
      raise(
        "sv-devel: DPI libraries are only supported by the 'vcs' simulator, '%s' is not supported",
        simulator
      )
    end
  end
end
