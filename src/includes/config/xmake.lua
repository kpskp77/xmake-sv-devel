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
-- The typed configuration APIs of the sv-devel addon:
--
-- They are registered as target-scoped APIs. Since the xmake project root
-- scope is the target scope, they can also be called in the global scope to set
-- defaults for all targets; a target-level call overrides the global one.
--
--   includes("@addon/sv-devel/config")
--
--   target("tb")
--       add_rules("@addon/sv-devel/binary")
--       set_simulator("vcs")
--       set_top("tb")
--       add_plusargs("+EXTRA")
--   end
--
-- @file        includes/config/xmake.lua

option("waveform", function()
  set_default("none")
  set_values("none", "vcd", "fst", "fsdb")
  set_description("Set the waveform profile for SystemVerilog simulation")
end)

local prefix = "svdevel."

local apis = {
  values = {
    {
      "target.set_simulator",
      function(interp, simulator)
        interp:api_call("set_values", prefix .. "simulator", simulator)
      end,
    },
    {
      "target.set_top",
      function(interp, top)
        interp:api_call("set_values", prefix .. "top", top)
      end,
    },
    {
      "target.add_plusargs",
      function(interp, ...)
        interp:api_call("add_values", prefix .. "plusargs", ...)
      end,
    },
    {
      "target.add_svflags",
      function(interp, ...)
        interp:api_call("add_values", prefix .. "flags", ...)
      end,
    },
    {
      "target.set_timing",
      function(interp, enabled)
        interp:api_call("set_values", prefix .. "timing", enabled)
      end,
    },
    {
      "target.set_filelist",
      function(interp, enabled)
        interp:api_call("set_values", prefix .. "filelist", enabled)
      end,
    },
    {
      "target.set_waveform",
      function(interp, profile)
        interp:api_call("set_values", prefix .. "waveform", profile)
      end,
    },
  },
}

interp_add_scopeapis(apis)
