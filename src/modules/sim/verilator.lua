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
-- Verilator build command
--
-- @file        modules/sim/verilator.lua

local config = import("@self.sim.config", { anonymous = true })
local tools = import("@self.sim.tools", { anonymous = true })

-- the language flags of verilator
local _LANGUAGES = {
  ["v1364-1995"] = "+1364-1995ext+v",
  ["v1364-2001"] = "+1364-2001ext+v",
  ["v1364-2005"] = "+1364-2005ext+v",
  ["v1800-2005"] = "+1800-2005ext+v",
  ["v1800-2009"] = "+1800-2009ext+v",
  ["v1800-2012"] = "+1800-2012ext+v",
  ["v1800-2017"] = "+1800-2017ext+v",
  ["v1800-2023"] = "+1800-2023ext+v",
}

-- get the trace flags of verilator
local function _trace_flags(target)
  local profile = config.trace(target)
  if profile == "vcd" then return { "--trace" } end
  if profile == "fst" then return { "--trace-fst" } end
  return {}
end

-- build the target file with verilator --binary
function build(target, batchcmds, opt, sources)
  local verilator = tools.tool(target, "verilator", "verilator")
  local major = tools.verilator_major(target, verilator)
  if major < 5 then
    raise(
      "sv-devel: verilator 5.0+ is required for the '--binary' simulator, please upgrade verilator"
    )
  end

  local top = config.value(target, "sv.top")
  if not top then
    raise('sv-devel: please set the top module for verilator, e.g. add_values("sv.top", "tb")')
  end

  local targetfile = config.absolute(target:targetfile())
  local mdir = config.absolute(path.join(config.variant_dir(target), "verilator"))
  local argv = { "--binary", "--top-module", top, "--Mdir", mdir, "-o", targetfile, "-Wno-fatal" }
  table.join2(argv, _trace_flags(target))
  if config.value_boolean(target, "sv.timing", true) then table.insert(argv, "--timing") end

  local language = config.language(target)
  local flag = _LANGUAGES[language]
  if not flag then
    raise(
      "sv-devel: unknown language '%s' for verilator, supported: %s",
      language,
      table.concat(table.keys(_LANGUAGES), ", ")
    )
  end
  table.insert(argv, flag)

  for _, define in ipairs(config.defines(target)) do
    table.insert(argv, "-D" .. define)
  end
  for _, dir in ipairs(config.includedirs(target)) do
    table.insert(argv, "-I" .. dir)
  end
  table.join2(argv, config.flags(target))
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

-- check the syntax of the systemverilog sources with verilator --lint-only
function check(target, batchcmds, opt, sources)
  local verilator = tools.tool(target, "verilator", "verilator")
  local topfile = config.absolute(path.join(config.check_dir(target), "verilator_top.sv"))
  os.mkdir(path.directory(topfile))
  io.writefile(topfile, "module sv_devel_syntax_check_top; endmodule\n")
  local argv = {
    "--lint-only",
    "-Wno-fatal",
    "--top-module",
    "sv_devel_syntax_check_top",
  }
  table.join2(argv, _trace_flags(target))

  local language = config.language(target)
  local flag = _LANGUAGES[language]
  if not flag then
    raise(
      "sv-devel: unknown language '%s' for verilator, supported: %s",
      language,
      table.concat(table.keys(_LANGUAGES), ", ")
    )
  end
  table.insert(argv, flag)

  for _, define in ipairs(config.defines(target)) do
    table.insert(argv, "-D" .. define)
  end
  for _, dir in ipairs(config.includedirs(target)) do
    table.insert(argv, "-I" .. dir)
  end
  table.join2(argv, config.flags(target))
  table.join2(argv, sources)
  table.insert(argv, topfile)

  batchcmds:show_progress(opt.progress, "${color.build.target}checking.verilator %s", target:name())
  batchcmds:vrunv(verilator, argv)
  batchcmds:add_depfiles(sources)
  batchcmds:set_depcache(target:dependfile(config.check_cache(target)))
end
