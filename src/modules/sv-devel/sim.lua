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
-- SystemVerilog simulation: dependency collection, build commands and run
--
-- @file        sim.lua

import("core.base.hashset")
import("core.base.option")
import("@self.sv-devel.manifest")

-- the packages which provide the simulators themselves
local _TOOL_PACKAGES = hashset.of("iverilog", "verilator", "vcs")

-- the source extensions we compile
local _SOURCE_EXTS = hashset.of(".sv", ".v")

-- the -g flags of iverilog
local _IVERILOG_LANGUAGES = {
  ["v1364-1995"] = "-g1995",
  ["v1364-2001"] = "-g2001",
  ["v1364-2005"] = "-g2005",
  ["v1800-2005"] = "-g2005-sv",
  ["v1800-2009"] = "-g2009",
  ["v1800-2012"] = "-g2012",
  ["v1800-2017"] = "-g2017",
}

-- the language flags of verilator
local _VERILATOR_LANGUAGES = {
  ["v1364-1995"] = "+1364-1995ext+v",
  ["v1364-2001"] = "+1364-2001ext+v",
  ["v1364-2005"] = "+1364-2005ext+v",
  ["v1800-2005"] = "+1800-2005ext+v",
  ["v1800-2009"] = "+1800-2009ext+v",
  ["v1800-2012"] = "+1800-2012ext+v",
  ["v1800-2017"] = "+1800-2017ext+v",
  ["v1800-2023"] = "+1800-2023ext+v",
}

-- the language flags of vcs
--
-- vcs enables systemverilog with -sverilog, the older verilog standards are
-- selected with +v2k (or the default verilog mode for 1995)
--
local _VCS_LANGUAGES = {
  ["v1364-1995"] = "",
  ["v1364-2001"] = "+v2k",
  ["v1364-2005"] = "+v2k",
  ["v1800-2005"] = "-sverilog",
  ["v1800-2009"] = "-sverilog",
  ["v1800-2012"] = "-sverilog",
  ["v1800-2017"] = "-sverilog",
  ["v1800-2023"] = "-sverilog",
}

local _DEFAULT_LANGUAGE = "v1800-2012"

-- flatten the given values, they can be nested by add_values()
--
function _flatten(list, values)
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
--
function _values(target, name)
  return _flatten({}, target:values(name))
end

-- get the last value of the given name
--
function _value(target, name)
  local values = _values(target, name)
  return values[#values]
end

-- get the boolean value of the given name
--
function _value_boolean(target, name, default)
  local value = _value(target, name)
  if value == nil then return default end
  return value == true or value == "true" or value == "yes" or value == 1
end

-- is the given file a systemverilog source?
--
function _is_source(file)
  return _SOURCE_EXTS:has(path.extension(file):lower())
end

-- get the language of the target, e.g. v1800-2012
--
function _language(target)
  local languages = target:get("languages")
  if languages then
    for _, language in ipairs(languages) do
      if language:startswith("v") then return language end
    end
  end
  return nil
end

-- get all defines of the target (including the ones exported by ip packages)
--
function _defines(target)
  local defines = {}
  local seen = hashset.new()
  local function add(define)
    if not seen:has(define) then
      seen:insert(define)
      table.insert(defines, define)
    end
  end
  for _, define in ipairs(table.wrap(target:get("defines"))) do
    add(define)
  end
  for _, define in ipairs(target:data("sv.ipdefines") or {}) do
    add(define)
  end
  return defines
end

-- get all include dirs of the target (including the ones exported by ip packages)
--
function _includedirs(target)
  local incdirs = {}
  local seen = hashset.new()
  local function add(dir)
    if dir and not seen:has(dir) then
      seen:insert(dir)
      table.insert(incdirs, dir)
    end
  end
  for _, dir in ipairs(table.wrap(target:get("includedirs"))) do
    add(dir)
  end
  for _, dir in ipairs(target:data("sv.ipincdirs") or {}) do
    add(dir)
  end
  return incdirs
end

-- get the ordered source files: the ip sources first, then the target sources
--
function _sourcefiles(target)
  local sources = {}
  local seen = hashset.new()
  local function add(file)
    local key = file:lower()
    if not seen:has(key) then
      seen:insert(key)
      table.insert(sources, file)
    end
  end
  for _, file in ipairs(target:data("sv.ipfiles") or {}) do
    add(file)
  end
  local own = {}
  for _, sourcebatch in pairs(target:sourcebatches()) do
    for _, file in ipairs(table.wrap(sourcebatch.sourcefiles)) do
      if _is_source(file) then table.insert(own, file) end
    end
  end
  table.sort(own)
  for _, file in ipairs(own) do
    add(file)
  end
  return sources
end

-- get the simulator backend, iverilog, verilator or vcs
--
-- `sv.simulator` is the canonical value, `sv.backend` is kept as an alias
--
function _backend(target)
  local backend = target:data("sv.simulator")
    or target:data("sv.backend")
    or _value(target, "sv.simulator")
    or _value(target, "sv.backend")
    or "iverilog"
  if backend ~= "iverilog" and backend ~= "verilator" and backend ~= "vcs" then
    raise("unknown sv backend '%s', supported backends: iverilog, verilator, vcs", backend)
  end
  return backend
end

-- select the toolchain if the user does not set one: prefer the given package
--
function _select_toolchain(target, backend)
  if #table.wrap(target:get("toolchains")) > 0 then return end
  local haspkg = false
  local pkgs = target:pkgs()
  if pkgs then
    for _, package in ipairs(pkgs) do
      if package:name() == backend then
        haspkg = true
        break
      end
    end
  end
  -- vcs is provided by this addon as an addon toolchain, the builtin ones
  -- (iverilog, verilator) live in xmake itself
  local toolchain = backend
  if backend == "vcs" then toolchain = "@addon/sv-devel/vcs" end
  if haspkg then
    target:set("toolchains", toolchain .. "@" .. backend)
  else
    target:set("toolchains", toolchain)
  end
end

-- collect the systemverilog sources of the ip packages the target depends on
--
function _add_ip_packages(target)
  local files, incdirs, defines = {}, {}, {}
  for _, package in ipairs(target:orderpkgs()) do
    local name = package:name()
    if not _TOOL_PACKAGES:has(name) then
      local info = manifest.load(package)
      if info then
        if not info.manifest then
          cprint(
            "${color.warning}warning: package(%s) provides systemverilog sources without a sv.lua manifest, "
              .. "scanning %s",
            name,
            package:installdir()
          )
        end
        table.join2(files, info.files)
        table.join2(incdirs, info.includedirs)
        table.join2(defines, info.defines)
      end
    end
  end
  target:data_set("sv.ipfiles", files)
  target:data_set("sv.ipincdirs", table.unique(incdirs))
  target:data_set("sv.ipdefines", table.unique(defines))
end

-- the target rule load script
--
function on_load(target)
  target:set("kind", "binary")

  local backend = _backend(target)
  target:data_set("sv.simulator", backend)
  if backend == "iverilog" and not target:get("extension") then target:set("extension", ".vvp") end

  _select_toolchain(target, backend)
  _add_ip_packages(target)
end

-- write the file list which can also be consumed by other simulators
--
function _write_filelist(target, sources)
  if not _value_boolean(target, "sv.filelist", true) then return nil end
  local filelist = path.join(target:autogendir(), "sv", target:name() .. ".f")
  local lines = { "// generated by xmake-sv-devel, do not edit" }
  for _, dir in ipairs(_includedirs(target)) do
    table.insert(lines, "+incdir+" .. dir)
  end
  for _, define in ipairs(_defines(target)) do
    table.insert(lines, "+define+" .. define)
  end
  for _, source in ipairs(sources) do
    table.insert(lines, source)
  end
  os.mkdir(path.directory(filelist))
  io.writefile(filelist, table.concat(lines, "\n") .. "\n")
  return filelist
end

-- get the absolute path from the given project-relative path
--
function _absolute(p)
  if path.is_absolute(p) then return path.normalize(p) end
  return path.normalize(path.join(os.projectdir(), p))
end

-- get the tool from the given toolchain
--
function _tool(target, backend, name)
  local toolchain = target:toolchain(backend)
  if not toolchain then
    raise(
      'sv-devel: toolchain(%s) not found, please install %s or set_toolchains("%s")',
      backend,
      backend,
      backend
    )
  end
  local tool = toolchain:config(name)
  if not tool or tool == "" then
    raise("sv-devel: '%s' not found, please install %s first", name, backend)
  end
  return tool
end

-- the verilator version check, --binary requires 5.0+
--
function _verilator_major(target, verilator)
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

-- build the target file with iverilog
--
function _build_iverilog(target, batchcmds, opt, sources)
  local iverilog = _tool(target, "iverilog", "iverilog")
  local targetfile = _absolute(target:targetfile())
  local argv = { "-o", targetfile }

  local language = _language(target) or _DEFAULT_LANGUAGE
  if language then
    local flag = _IVERILOG_LANGUAGES[language]
    if not flag then
      raise(
        "sv-devel: unknown language '%s' for iverilog, supported: %s",
        language,
        table.concat(table.keys(_IVERILOG_LANGUAGES), ", ")
      )
    end
    table.insert(argv, flag)
  end

  for _, define in ipairs(_defines(target)) do
    table.insert(argv, "-D" .. define)
  end
  for _, dir in ipairs(_includedirs(target)) do
    table.insert(argv, "-I" .. dir)
  end

  local top = _value(target, "sv.top")
  if top then table.insert(argv, "-s" .. top) end

  table.join2(argv, _flags(target, "iverilog"))
  table.join2(argv, sources)

  batchcmds:mkdir(path.directory(targetfile))
  batchcmds:show_progress(
    opt.progress,
    "${color.build.target}building.iverilog %s",
    path.filename(targetfile)
  )
  batchcmds:vrunv(iverilog, argv)
  batchcmds:add_depfiles(sources)
  batchcmds:set_depmtime(os.mtime(targetfile))
  batchcmds:set_depcache(target:dependfile(targetfile))
end

-- build the target file with verilator --binary
--
function _build_verilator(target, batchcmds, opt, sources)
  local verilator = _tool(target, "verilator", "verilator")
  local major = _verilator_major(target, verilator)
  if major < 5 then
    raise(
      "sv-devel: verilator 5.0+ is required for the '--binary' simulator backend, please upgrade verilator"
    )
  end

  local top = _value(target, "sv.top")
  if not top then
    raise('sv-devel: please set the top module for verilator, e.g. add_values("sv.top", "tb")')
  end

  local targetfile = _absolute(target:targetfile())
  local mdir = _absolute(path.join(target:autogendir(), "sv", "verilator"))
  local argv = { "--binary", "--top-module", top, "--Mdir", mdir, "-o", targetfile, "-Wno-fatal" }
  if _value_boolean(target, "sv.timing", true) then table.insert(argv, "--timing") end

  local language = _language(target) or _DEFAULT_LANGUAGE
  local flag = _VERILATOR_LANGUAGES[language]
  if not flag then
    raise(
      "sv-devel: unknown language '%s' for verilator, supported: %s",
      language,
      table.concat(table.keys(_VERILATOR_LANGUAGES), ", ")
    )
  end
  table.insert(argv, flag)

  for _, define in ipairs(_defines(target)) do
    table.insert(argv, "-D" .. define)
  end
  for _, dir in ipairs(_includedirs(target)) do
    table.insert(argv, "-I" .. dir)
  end
  table.join2(argv, _flags(target, "verilator"))
  table.join2(argv, sources)

  batchcmds:mkdir(mdir)
  batchcmds:mkdir(path.directory(targetfile))
  batchcmds:show_progress(
    opt.progress,
    "${color.build.target}building.verilator %s",
    path.filename(targetfile)
  )
  batchcmds:vrunv(verilator, argv)
  batchcmds:add_depfiles(sources)
  batchcmds:set_depmtime(os.mtime(targetfile))
  batchcmds:set_depcache(target:dependfile(targetfile))
end

-- build the simulation executable with synopsys vcs
--
function _build_vcs(target, batchcmds, opt, sources)
  local vcs = _tool(target, "vcs", "vcs")
  local targetfile = _absolute(target:targetfile())
  local mdir = _absolute(path.join(target:autogendir(), "sv", "vcs"))
  local argv = { "-full64", "-timescale=1ns/1ps", "-Mdir=" .. mdir, "-o", targetfile }

  local language = _language(target) or _DEFAULT_LANGUAGE
  local flag = _VCS_LANGUAGES[language]
  if flag == nil then
    raise(
      "sv-devel: unknown language '%s' for vcs, supported: %s",
      language,
      table.concat(table.keys(_VCS_LANGUAGES), ", ")
    )
  end
  if flag ~= "" then table.insert(argv, flag) end

  local top = _value(target, "sv.top")
  if top then
    table.insert(argv, "-top")
    table.insert(argv, top)
  end

  for _, define in ipairs(_defines(target)) do
    table.insert(argv, "+define+" .. define)
  end
  for _, dir in ipairs(_includedirs(target)) do
    table.insert(argv, "+incdir+" .. dir)
  end
  table.join2(argv, _flags(target, "vcs"))
  table.join2(argv, sources)

  batchcmds:mkdir(mdir)
  batchcmds:mkdir(path.directory(targetfile))
  batchcmds:show_progress(
    opt.progress,
    "${color.build.target}building.vcs %s",
    path.filename(targetfile)
  )
  batchcmds:vrunv(vcs, argv)
  batchcmds:add_depfiles(sources)
  batchcmds:set_depmtime(os.mtime(targetfile))
  batchcmds:set_depcache(target:dependfile(targetfile))
end

-- get the flags of the given backend
--
function _flags(target, backend)
  local flags = {}
  table.join2(flags, _values(target, "sv.flags"))
  table.join2(flags, _values(target, backend .. ".flags"))
  return flags
end

-- the target rule build script
--
function build(target, batchcmds, opt)
  local sources = _sourcefiles(target)
  if #sources == 0 then
    raise(
      "sv-devel: target(%s) has no systemverilog sources, please add some .sv/.v files",
      target:name()
    )
  end
  _write_filelist(target, sources)

  local backend = _backend(target)
  if backend == "iverilog" then
    _build_iverilog(target, batchcmds, opt, sources)
  elseif backend == "vcs" then
    _build_vcs(target, batchcmds, opt, sources)
  else
    _build_verilator(target, batchcmds, opt, sources)
  end
end

-- the target rule run script
--
function run(target)
  local targetfile = _absolute(target:targetfile())
  if not os.isfile(targetfile) then
    raise("sv-devel: %s not found, please run `xmake build %s` first", targetfile, target:name())
  end

  local args = {}
  table.join2(args, _values(target, "sv.plusargs"))
  table.join2(args, table.wrap(option.get("arguments") or target:get("runargs")))

  if _backend(target) == "iverilog" then
    local vvp = _tool(target, "iverilog", "vvp")
    os.execv(vvp, table.join2({ "-n", targetfile }, args))
  else
    os.execv(targetfile, args)
  end
end
