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
-- SystemVerilog IP package collection
--
-- @file        modules/sim/packages.lua

import("core.base.hashset")

local metadata = import("@self.sim.metadata", { anonymous = true })

-- the packages which provide the simulators themselves
local _TOOL_PACKAGES = hashset.of("iverilog", "verilator", "vcs")

local _SHARED_EXTS = hashset.of(".so", ".dll", ".dylib")

-- is the given file a dynamic library?
local function _is_shared_library(file)
  return _SHARED_EXTS:has(path.extension(file):lower())
end

-- find the dynamic libraries installed by a package
local function _package_shared_libraries(installdir)
  local libs = {}
  local seen = hashset.new()
  local function scan(dir, recursive)
    if not os.isdir(dir) then return end
    local pattern = recursive and path.join(dir, "**") or path.join(dir, "*")
    for _, file in ipairs(os.files(pattern)) do
      if os.isfile(file) and _is_shared_library(file) then
        local absolute = path.absolute(file)
        local key = absolute:lower()
        if not seen:has(key) then
          seen:insert(key)
          table.insert(libs, absolute)
        end
      end
    end
  end
  scan(installdir, false)
  scan(path.join(installdir, "lib"), true)
  scan(path.join(installdir, "bin"), true)
  table.sort(libs)
  return libs
end

-- resolve a package-exported path against the package installdir
local function _package_path(installdir, p)
  if path.is_absolute(p) then return path.normalize(p) end
  return path.normalize(path.join(installdir, p))
end

-- load the xmake manifest of an installed package
local function _load_package_manifest(installdir)
  local filepath = path.join(installdir, "manifest.txt")
  if not os.isfile(filepath) then return nil end
  local manifest, errors = io.load(filepath)
  if not manifest then
    raise("sv-devel: invalid package manifest %s: %s", filepath, errors or "unknown error")
  end
  return manifest
end

-- resolve the install directory of a package dependency from its manifest entry
local function _dependency_installdir(installdir, name, info)
  if not info or not info.buildhash then return nil end
  local root = installdir
  for _ = 1, 4 do
    root = path.directory(root)
  end
  local dirname = name:lower():gsub("::", "_")
  return path.join(
    root,
    dirname:sub(1, 1):lower(),
    dirname,
    info.version or "latest",
    info.buildhash
  )
end

-- collect the target's packages and the packages of its local dependency
-- targets in dependency order, including transitive package dependencies
local function _target_packages(target)
  local packages = {}
  local seen = hashset.new()

  local function add_package(name, installdir)
    if not installdir or seen:has(installdir) then return end
    seen:insert(installdir)
    local manifest = _load_package_manifest(installdir)
    if manifest and manifest.deps then
      local depnames = {}
      for depname in pairs(manifest.deps) do
        table.insert(depnames, depname)
      end
      table.sort(depnames)
      for _, depname in ipairs(depnames) do
        local depdir = _dependency_installdir(installdir, depname, manifest.deps[depname])
        if depdir and os.isdir(depdir) then add_package(depname, depdir) end
      end
    end
    table.insert(packages, { name = name, installdir = installdir })
  end

  for _, package in ipairs(target:orderpkgs()) do
    add_package(package:name(), package:installdir())
  end
  for _, dep in ipairs(target:orderdeps()) do
    for _, package in ipairs(dep:orderpkgs()) do
      add_package(package:name(), package:installdir())
    end
  end
  return packages
end

-- collect the systemverilog sources and values of the ip packages the target
-- depends on from their installed metadata
function add_ip_packages(target)
  local files, incdirs, defines, dpilibs = {}, {}, {}, {}
  for _, package in ipairs(_target_packages(target)) do
    if not _TOOL_PACKAGES:has(package.name) then
      local metadata_info = metadata.load_metadata(package.installdir)
      if metadata_info then
        for _, source in ipairs(table.wrap(metadata_info.sources)) do
          local file = _package_path(package.installdir, source)
          if not os.isfile(file) then
            raise("sv-devel: package source '%s' not found: %s", source, file)
          end
          table.insert(files, file)
        end
        for _, name in ipairs({ "includedirs", "sysincludedirs" }) do
          for _, dir in ipairs(table.wrap(metadata_info[name])) do
            table.insert(incdirs, _package_path(package.installdir, dir))
          end
        end
        for _, define in ipairs(table.wrap(metadata_info.defines)) do
          table.insert(defines, tostring(define))
        end
      end
      -- native C/C++ shared targets are installed as dynamic libraries
      for _, file in ipairs(_package_shared_libraries(package.installdir)) do
        table.insert(dpilibs, file)
      end
    end
  end
  target:data_set("sv.ipfiles", files)
  target:data_set("sv.ipincdirs", table.unique(incdirs))
  target:data_set("sv.ipdefines", table.unique(defines))
  target:data_set("sv.ipdpilibs", table.unique(dpilibs))
end
