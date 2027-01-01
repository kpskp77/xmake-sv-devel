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
-- The Synopsys VCS toolchain provided by the sv-devel addon
--
-- @file        toolchains/vcs/xmake.lua

toolchain("vcs")
set_homepage("https://www.synopsys.com/design-verification/simulation/vcs.html")
set_description("Synopsys VCS simulator")

set_kind("standalone")

on_check(function(toolchain)
  import("lib.detect.find_tool")
  local paths = {}
  for _, package in ipairs(toolchain:packages()) do
    local envs = package:envs()
    if envs then table.join2(paths, envs.PATH) end
  end
  local vcs_home = os.getenv("VCS_HOME")
  if vcs_home and os.isdir(vcs_home) then table.insert(paths, path.join(vcs_home, "bin")) end
  local vcs = find_tool("vcs", { paths = paths, check = "-ID" })
  if vcs and vcs.program then
    toolchain:config_set("vcs", vcs.program)
    cprint("${dim}checking for vcs ... ${color.success}%s", path.filename(vcs.program))
  else
    cprint("${dim}checking for vcs ... ${color.nothing}${text.nothing}")
    raise("vcs not found!")
  end
  return true
end)
