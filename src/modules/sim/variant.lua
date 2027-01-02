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
-- SystemVerilog simulation build variant helpers
--
-- @file        modules/sim/variant.lua

-- get the build variant key from the waveform profile
function key(waveform)
  return waveform
end

-- get the build variant directory under the target autogen directory
function dir(target, simulator, waveform)
  return path.join(target:autogendir(), "sv", simulator, key(waveform))
end
