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
-- Icarus Verilog build command
--
-- @file        modules/sim/iverilog.lua

local config = import("@self.sim.config", { anonymous = true })
local tools = import("@self.sim.tools", { anonymous = true })

-- the -g flags of iverilog
local _LANGUAGES = {
  ["v1364-1995"] = "-g1995",
  ["v1364-2001"] = "-g2001",
  ["v1364-2005"] = "-g2005",
  ["v1800-2005"] = "-g2005-sv",
  ["v1800-2009"] = "-g2009",
  ["v1800-2012"] = "-g2012",
  ["v1800-2017"] = "-g2017",
}

-- build the target file with iverilog
function build(target, batchcmds, opt, sources)
  local iverilog = tools.tool(target, "iverilog", "iverilog")
  local targetfile = config.absolute(target:targetfile())
  local argv = { "-o", targetfile }

  local language = config.language(target)
  local flag = _LANGUAGES[language]
  if not flag then
    raise(
      "sv-devel: unknown language '%s' for iverilog, supported: %s",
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

  local top = config.value(target, "sv.top")
  if top then table.insert(argv, "-s" .. top) end

  table.join2(argv, config.flags(target, "iverilog"))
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

-- check the syntax of the systemverilog sources with iverilog
function check(target, batchcmds, opt, sources)
  local iverilog = tools.tool(target, "iverilog", "iverilog")
  local topfile = config.absolute(path.join(target:autogendir(), "sv", "check", "iverilog_top.sv"))
  os.mkdir(path.directory(topfile))
  io.writefile(topfile, "module sv_devel_syntax_check_top; endmodule\n")
  local argv = { "-tnull", "-s", "sv_devel_syntax_check_top" }

  local language = config.language(target)
  local flag = _LANGUAGES[language]
  if not flag then
    raise(
      "sv-devel: unknown language '%s' for iverilog, supported: %s",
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

  table.join2(argv, config.flags(target, "iverilog"))
  table.join2(argv, sources)
  table.insert(argv, topfile)

  batchcmds:show_progress(opt.progress, "${color.build.target}checking.iverilog %s", target:name())
  batchcmds:vrunv(iverilog, argv)
  batchcmds:add_depfiles(sources)
  batchcmds:set_depcache(target:dependfile(config.check_cache(target)))
end
