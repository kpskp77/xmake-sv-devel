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
import("lib.detect.find_library")

local config = import("@self.sim.config", { anonymous = true })
local metadata = import("@self.sim.metadata", { anonymous = true })
local packages = import("@self.sim.packages", { anonymous = true })

-- is the given file a dynamic library?
local function _is_shared_library(file)
  local filename = path.filename(file):lower()
  return filename:endswith(".so")
    or filename:match("%.so%.") ~= nil
    or filename:endswith(".dylib")
    or filename:endswith(".dll")
end

-- is the given file a static library?
local function _is_static_library(file)
  local filename = path.filename(file):lower()
  return filename:endswith(".a") or filename:endswith(".lib")
end

-- is the library located in one of the resolved link directories?
-- (system libraries must not be loaded as DPI libraries)
local function _in_linkdirs(file, linkdirs)
  local dir = path.directory(path.absolute(file)):lower()
  for _, linkdir in ipairs(linkdirs) do
    if dir == linkdir:lower() then return true end
  end
  return false
end

-- resolve a link name to a library file with the same rules xmake uses
local function _resolve_link(link, linkdirs)
  if type(link) ~= "string" then return nil end
  if path.is_absolute(link) then
    local file = path.normalize(link)
    if os.isfile(file) then
      return { filename = path.filename(file), linkdir = path.directory(file) }
    end
    return nil
  end
  for _, kind in ipairs({ "shared", "static" }) do
    local info = find_library(link, linkdirs, { kind = kind })
    if info and _in_linkdirs(path.join(info.linkdir, info.filename), linkdirs) then return info end
  end
  return nil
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

  -- collect the C/C++ shared libraries to load as DPI libraries and the
  -- static libraries linked by native targets: package values are resolved by
  -- xmake, local dependencies are taken from their target outputs
  local dpilibs, staticlibs, libdirs = {}, {}, {}
  local sharedseen, staticseen, dirseen = hashset.new(), hashset.new(), hashset.new()
  local function add_dpilib(file)
    if not file then return end
    local absolute = config.absolute(file)
    local key = absolute:lower()
    if not sharedseen:has(key) then
      sharedseen:insert(key)
      table.insert(dpilibs, absolute)
      local dir = path.directory(absolute)
      if not dirseen:has(dir) then
        dirseen:insert(dir)
        table.insert(libdirs, dir)
      end
    end
  end
  local function add_staticlib(file)
    if not file then return end
    local absolute = config.absolute(file)
    local key = absolute:lower()
    if not staticseen:has(key) then
      staticseen:insert(key)
      table.insert(staticlibs, absolute)
    end
  end

  local linkdirs = {}
  for _, dir in ipairs(config.native_values(target, "linkdirs")) do
    table.insert(linkdirs, config.absolute(dir))
  end
  local resolved = false
  for _, link in ipairs(config.native_values(target, "links")) do
    local info = _resolve_link(link, linkdirs)
    if info then
      local file = path.join(info.linkdir, info.filename)
      if _is_shared_library(file) then
        resolved = true
        add_dpilib(file)
      elseif _is_static_library(file) then
        resolved = true
        add_staticlib(file)
      end
    end
  end
  if not resolved then
    -- fallback for custom package fetch results which only provide libfiles
    for _, file in ipairs(config.native_values(target, "libfiles")) do
      if _is_shared_library(file) then
        add_dpilib(file)
      elseif _is_static_library(file) then
        add_staticlib(file)
      end
    end
  end

  for _, dep in ipairs(target:orderdeps()) do
    if not dep:data("sv.library") then
      if dep:kind() == "shared" then
        add_dpilib(dep:targetfile())
      elseif dep:kind() == "static" then
        add_staticlib(dep:targetfile())
      end
    end
  end

  target:data_set("sv.dpilibs", dpilibs)
  target:data_set("sv.staticlibs", staticlibs)
  target:data_set("sv.libdirs", libdirs)

  if not target:data("sv.library") then
    local simulator = config.simulator(target)
    if #dpilibs > 0 and simulator ~= "vcs" then
      raise(
        "sv-devel: DPI libraries are only supported by the 'vcs' simulator, '%s' is not supported",
        simulator
      )
    end
    if #staticlibs > 0 and simulator == "vcs" then
      raise(
        "sv-devel: static C/C++ library '%s' cannot be loaded as a DPI library by vcs, please build it as a shared library",
        staticlibs[1]
      )
    end
  end
end
