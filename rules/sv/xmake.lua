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
-- The rule which builds a systemverilog simulation binary
--
-- usage:
--
--   add_rules("@addon/sv/binary")
--   target("tb")
--       add_files("src/*.sv")
--       add_packages("uvm")    -- any package providing sv.lua
--
-- @file        rules/sv/xmake.lua

rule("binary")

    set_extensions(".sv", ".v", ".svh", ".vh")

    -- the sources are compiled by the single simulator command, so we need
    -- this rule to accept the source files and dispatch them to on_linkcmd()
    on_buildcmd_files(function (target, batchcmds, sourcebatch, opt)
    end)

    on_load(function (target)
        import("@self.sv.sim")
        sim.on_load(target)
    end)

    on_linkcmd(function (target, batchcmds, opt)
        import("@self.sv.sim")
        sim.build(target, batchcmds, opt)
    end)

    on_run(function (target)
        import("@self.sv.sim")
        sim.run(target)
    end)
