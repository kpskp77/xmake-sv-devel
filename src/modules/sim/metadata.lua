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
-- SystemVerilog IP package metadata
--
-- @file        modules/sim/metadata.lua

import("core.base.hashset")
import("private.action.clean.remove_files")

local _SOURCE_EXTS = hashset.of(".sv", ".v")

local _METADATA_RELPATH = "share/sv-devel/package.lua"

-- is the given file a systemverilog source?
function is_source(file)
  return _SOURCE_EXTS:has(path.extension(file):lower())
end

-- get the metadata file path in the package install directory
local function _metadata_path(installdir)
  return path.join(installdir, _METADATA_RELPATH)
end

-- write the metadata file to the package install directory
function write_metadata(installdir, metadata)
  local filepath = _metadata_path(installdir)
  os.mkdir(path.directory(filepath))
  io.writefile(filepath, string.serialize(metadata, { indent = true }))
end

-- remove the metadata file from the package install directory
function remove_metadata(installdir)
  remove_files(_metadata_path(installdir), { emptydir = true })
end

-- load the metadata file from the package install directory
--
-- returns nil for packages which are not systemverilog IP packages
function load_metadata(installdir)
  local filepath = _metadata_path(installdir)
  if not os.isfile(filepath) then return nil end
  local metadata, errors = io.load(filepath)
  if not metadata then
    raise("sv-devel: invalid package metadata %s: %s", filepath, errors or "unknown error")
  end
  return metadata
end
