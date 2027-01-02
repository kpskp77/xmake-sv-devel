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
-- SystemVerilog simulation public API
--
-- @file        sim.lua

local config = import("@self.sim.config", { anonymous = true })
local metadata = import("@self.sim.metadata", { anonymous = true })
local dependencies = import("@self.sim.dependencies", { anonymous = true })
local build_impl = import("@self.sim.build", { anonymous = true })
local run_impl = import("@self.sim.run", { anonymous = true })
local test_impl = import("@self.sim.test", { anonymous = true })

-- is the given file a systemverilog source?
function is_source(file)
  return metadata.is_source(file)
end

-- write the package metadata to the package install directory
function write_metadata(installdir, info)
  metadata.write_metadata(installdir, info)
end

-- collect package and local dependency values after all targets are loaded
function after_load(target)
  dependencies.after_load(target)
end

-- load the simulation binary rule configuration
function on_load(target)
  target:set("kind", "binary")

  local simulator = config.simulator(target)
  target:data_set("sv.simulator", simulator)
  config.validate_waveform(target)
  local variant = config.variant_key(target)
  target:data_set("sv.variant", variant)
  if simulator == "iverilog" and not target:get("extension") then
    target:set("extension", ".vvp")
  end
  target:set("targetdir", path.join(target:targetdir(), "sv", variant))

  config.select_toolchain(target, simulator)
end

-- load the IP library rule configuration
function on_library_load(target)
  target:set("kind", "headeronly")
  target:data_set("sv.library", true)

  local simulator = config.simulator(target)
  target:data_set("sv.simulator", simulator)
  config.validate_waveform(target)
  target:data_set("sv.variant", config.variant_key(target))
  config.select_toolchain(target, simulator)
end

-- build the simulation executable
function build(target, batchcmds, opt)
  build_impl.build(target, batchcmds, opt)
end

-- check the syntax of the systemverilog sources
function check(target, batchcmds, opt)
  build_impl.check(target, batchcmds, opt)
end

-- run the simulation executable
function run(target)
  run_impl.run(target)
end

-- run one `xmake test` test of the simulation executable
function test(target, opt)
  return test_impl.test(target, opt)
end
