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
-- Synopsys VCS build command
--
-- @file        modules/sim/vcs.lua

local config = import("@self.sim.config", { anonymous = true })
local tools = import("@self.sim.tools", { anonymous = true })

-- the language flags of vcs
--
-- vcs enables systemverilog with -sverilog, the older verilog standards are
-- selected with +v2k (or the default verilog mode for 1995)
local _LANGUAGES = {
  ["v1364-1995"] = "",
  ["v1364-2001"] = "+v2k",
  ["v1364-2005"] = "+v2k",
  ["v1800-2005"] = "-sverilog",
  ["v1800-2009"] = "-sverilog",
  ["v1800-2012"] = "-sverilog",
  ["v1800-2017"] = "-sverilog",
  ["v1800-2023"] = "-sverilog",
}

-- get the trace flags of vcs
local function _trace_flags(target)
  if config.trace(target) ~= "fsdb" then return {} end
  local home = config.value(target, "verdi_home")
  if home and home ~= "" then
    home = config.absolute(home)
  else
    home = os.getenv("VERDI_HOME")
  end
  if not home or home == "" then home = os.getenv("NOVAS_HOME") end
  if not home or home == "" then
    raise("sv-devel: fsdb trace requires Verdi, please set VERDI_HOME or call set_verdi_home()")
  end
  for _, dir in ipairs({
    path.join(home, "share", "PLI", "VCS", "LINUX64"),
    path.join(home, "share", "PLI", "VCS", "linux64"),
  }) do
    local tab = path.join(dir, "novas.tab")
    local lib = path.join(dir, "pli.a")
    if os.isfile(tab) and os.isfile(lib) then return { "-debug_access+all", "-P", tab, lib } end
  end
  raise(
    "sv-devel: Verdi PLI files (novas.tab and pli.a) were not found under '%s/share/PLI/VCS/LINUX64'",
    path.translate(home, "/")
  )
end

-- build the simulation executable with synopsys vcs
function build(target, batchcmds, opt, sources)
  local vcs = tools.tool(target, "vcs", "vcs")
  local targetfile = config.absolute(target:targetfile())
  local mdir = config.absolute(path.join(config.variant_dir(target), "vcs"))
  local argv = { "-full64", "-timescale=1ns/1ps", "-Mdir=" .. mdir, "-o", targetfile }
  table.join2(argv, _trace_flags(target))

  local language = config.language(target)
  local flag = _LANGUAGES[language]
  if flag == nil then
    raise(
      "sv-devel: unknown language '%s' for vcs, supported: %s",
      language,
      table.concat(table.keys(_LANGUAGES), ", ")
    )
  end
  if flag ~= "" then table.insert(argv, flag) end

  local top = config.value(target, "top")
  if top then
    table.insert(argv, "-top")
    table.insert(argv, top)
  end

  for _, define in ipairs(config.defines(target)) do
    table.insert(argv, "+define+" .. define)
  end
  for _, dir in ipairs(config.includedirs(target)) do
    table.insert(argv, "+incdir+" .. dir)
  end
  table.join2(argv, config.flags(target))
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

-- check the syntax of the systemverilog sources with vcs -parse_only
function check(target, batchcmds, opt, sources)
  local vcs = tools.tool(target, "vcs", "vcs")
  local mdir = config.absolute(path.join(config.check_dir(target), "vcs"))
  local output = config.absolute(path.join(config.check_dir(target), target:name() .. ".simv"))
  local argv = { "-full64", "-parse_only", "-timescale=1ns/1ps", "-Mdir=" .. mdir, "-o", output }
  table.join2(argv, _trace_flags(target))

  local language = config.language(target)
  local flag = _LANGUAGES[language]
  if flag == nil then
    raise(
      "sv-devel: unknown language '%s' for vcs, supported: %s",
      language,
      table.concat(table.keys(_LANGUAGES), ", ")
    )
  end
  if flag ~= "" then table.insert(argv, flag) end

  for _, define in ipairs(config.defines(target)) do
    table.insert(argv, "+define+" .. define)
  end
  for _, dir in ipairs(config.includedirs(target)) do
    table.insert(argv, "+incdir+" .. dir)
  end
  table.join2(argv, config.flags(target))
  table.join2(argv, sources)

  batchcmds:mkdir(mdir)
  batchcmds:mkdir(path.directory(output))
  batchcmds:show_progress(opt.progress, "${color.build.target}checking.vcs %s", target:name())
  batchcmds:vrunv(vcs, argv)
  batchcmds:add_depfiles(sources)
  batchcmds:set_depcache(target:dependfile(config.check_cache(target)))
end
