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
-- SystemVerilog target configuration helpers
--
-- @file        modules/sim/config.lua

import("core.base.hashset")

local metadata = import("@self.sim.metadata", { anonymous = true })
local variant = import("@self.sim.variant", { anonymous = true })

local _DEFAULT_LANGUAGE = "v1800-2012"
local _CONFIG_PREFIX = "svdevel."

local _WAVEFORM_PROFILES = {
  none = true,
  vcd = true,
  fst = true,
  fsdb = true,
}

local _WAVEFORM_SUPPORT = {
  iverilog = { none = true, vcd = true },
  verilator = { none = true, vcd = true, fst = true },
  vcs = { none = true, vcd = true, fsdb = true },
}

-- flatten the given values, they can be nested by add_values()
local function _flatten(list, values)
  for _, value in ipairs(table.wrap(values)) do
    if type(value) == "table" then
      _flatten(list, value)
    elseif value ~= nil then
      table.insert(list, value)
    end
  end
  return list
end

-- get all values of the given name
local function _values(target, name)
  return _flatten({}, target:values(_CONFIG_PREFIX .. name))
end

-- get the last value of the given name
local function _value(target, name)
  local values = _values(target, name)
  return values[#values]
end

-- get the boolean value of the given name
local function _value_boolean(target, name, default)
  local value = _value(target, name)
  if value == nil then return default end
  return value == true or value == "true" or value == "yes" or value == 1
end

-- get all values of the given name
function values(target, name)
  return _values(target, name)
end

-- get the last value of the given name
function value(target, name)
  return _value(target, name)
end

-- get the boolean value of the given name
function value_boolean(target, name, default)
  return _value_boolean(target, name, default)
end

-- get the language of the target, e.g. v1800-2012
function language(target)
  local languages = target:get("languages")
  if languages then
    for _, language in ipairs(languages) do
      if language:startswith("v") then return language end
    end
  end
  return _DEFAULT_LANGUAGE
end

-- get the normalized waveform profile of the target
function waveform(target)
  local value = _value(target, "waveform")
  if value == nil then value = get_config("waveform") end
  if value == nil or value == false then return "none" end
  if type(value) ~= "string" then
    raise(
      "sv-devel: invalid waveform profile '%s', expected one of: none, vcd, fst, fsdb",
      tostring(value)
    )
  end
  value = value:lower()
  if not _WAVEFORM_PROFILES[value] then
    raise("sv-devel: invalid waveform profile '%s', expected one of: none, vcd, fst, fsdb", value)
  end
  return value
end

-- get the waveform defines derived from the waveform profile
function waveform_defines(target)
  local profile = waveform(target)
  if profile == "none" then return {} end
  return { "SV_WAVEFORM", "SV_WAVEFORM_" .. profile:upper() }
end

-- validate that the simulator supports the requested waveform profile
function validate_waveform(target)
  local simulator = simulator(target)
  local profile = waveform(target)
  local supported = _WAVEFORM_SUPPORT[simulator]
  if not (supported and supported[profile]) then
    local profiles = {}
    for _, name in ipairs({ "none", "vcd", "fst", "fsdb" }) do
      if supported and supported[name] then table.insert(profiles, name) end
    end
    raise(
      "sv-devel: waveform profile '%s' is not supported by simulator '%s' (supported: %s)",
      profile,
      simulator,
      table.concat(profiles, ", ")
    )
  end
  return profile
end

-- get the values xmake resolves for the target, including its options,
-- packages and dependency targets
function native_values(target, name)
  local values = {}
  local seen = hashset.new()
  local function add(value)
    if type(value) == "table" then
      for _, item in ipairs(value) do
        add(item)
      end
    elseif value ~= nil then
      local key = tostring(value)
      if not seen:has(key) then
        seen:insert(key)
        table.insert(values, value)
      end
    end
  end
  for _, value in ipairs(table.wrap(target:get_from(name, "*"))) do
    add(value)
  end
  return values
end

-- get all defines of the target (including the ones exported by ip packages)
function defines(target)
  local defines = {}
  local seen = hashset.new()
  local function add(define)
    if not seen:has(define) then
      seen:insert(define)
      table.insert(defines, define)
    end
  end
  for _, define in ipairs(native_values(target, "defines")) do
    add(define)
  end
  for _, define in ipairs(target:data("sv.ipdefines") or {}) do
    add(define)
  end
  for _, define in ipairs(waveform_defines(target)) do
    add(define)
  end
  return defines
end

-- get all include dirs of the target (including the ones exported by ip packages)
function includedirs(target)
  local incdirs = {}
  local seen = hashset.new()
  local function add(dir)
    if dir and not seen:has(dir) then
      seen:insert(dir)
      table.insert(incdirs, dir)
    end
  end
  for _, name in ipairs({ "includedirs", "sysincludedirs" }) do
    for _, dir in ipairs(native_values(target, name)) do
      add(dir)
    end
  end
  for _, dir in ipairs(target:data("sv.ipincdirs") or {}) do
    add(dir)
  end
  return incdirs
end

-- get the C/C++ DPI shared libraries required by the target
function dpilibs(target)
  return table.wrap(target:data("sv.dpilibs"))
end

-- get the directories containing the required DPI shared libraries
function libdirs(target)
  return table.wrap(target:data("sv.libdirs"))
end

-- get the ordered source files: ip package sources, local dependency sources,
-- then the target's own sources
function sourcefiles(target)
  local sources = {}
  local seen = hashset.new()
  local function add(file)
    local key = file:lower()
    if not seen:has(key) then
      seen:insert(key)
      table.insert(sources, file)
    end
  end
  for _, key in ipairs({ "sv.ipfiles", "sv.depfiles" }) do
    for _, file in ipairs(target:data(key) or {}) do
      add(file)
    end
  end
  local own = {}
  for _, sourcebatch in pairs(target:sourcebatches()) do
    for _, file in ipairs(table.wrap(sourcebatch.sourcefiles)) do
      if metadata.is_source(file) then table.insert(own, file) end
    end
  end
  table.sort(own)
  for _, file in ipairs(own) do
    add(file)
  end
  return sources
end

-- get the simulator, iverilog, verilator or vcs
function simulator(target)
  local simulator = target:data("sv.simulator") or _value(target, "simulator") or "iverilog"
  if simulator ~= "iverilog" and simulator ~= "verilator" and simulator ~= "vcs" then
    raise("unknown sv simulator '%s', supported simulators: iverilog, verilator, vcs", simulator)
  end
  return simulator
end

-- select the toolchain if the user does not set one: prefer the given package
function select_toolchain(target, simulator)
  if #table.wrap(target:get("toolchains")) > 0 then return end
  local haspkg = false
  local pkgs = target:pkgs()
  if pkgs then
    for _, package in ipairs(pkgs) do
      if package:name() == simulator then
        haspkg = true
        break
      end
    end
  end
  -- vcs is provided by this addon as an addon toolchain, the builtin ones
  -- (iverilog, verilator) live in xmake itself
  local toolchain = simulator
  if simulator == "vcs" then toolchain = "@addon/sv-devel/vcs" end
  if haspkg then
    target:set("toolchains", toolchain .. "@" .. simulator)
  else
    target:set("toolchains", toolchain)
  end
end

-- get the extra flags passed to the simulator
function flags(target)
  return _values(target, "flags")
end

-- get the absolute path from the given project-relative path
function absolute(p)
  if path.is_absolute(p) then return path.normalize(p) end
  return path.normalize(path.join(os.projectdir(), p))
end

-- get the build variant key of the target
function variant_key(target)
  return variant.key(waveform(target))
end

-- get the build variant directory of the target
function variant_dir(target)
  return variant.dir(target, simulator(target), waveform(target))
end

-- write the file list which can also be consumed by other simulators
function write_filelist(target, sources)
  if not _value_boolean(target, "filelist", true) then return nil end
  local filelist = path.join(variant_dir(target), target:name() .. ".f")
  local lines = { "// generated by xmake-sv-devel, do not edit" }
  for _, dir in ipairs(includedirs(target)) do
    table.insert(lines, "+incdir+" .. dir)
  end
  for _, define in ipairs(defines(target)) do
    table.insert(lines, "+define+" .. define)
  end
  for _, source in ipairs(sources) do
    table.insert(lines, source)
  end
  os.mkdir(path.directory(filelist))
  io.writefile(filelist, table.concat(lines, "\n") .. "\n")
  return filelist
end
