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
-- The rules which build a systemverilog simulation and install IP libraries
--
-- usage:
--
--   add_rules("@addon/sv-devel/binary")
--   target("tb")
--       add_files("src/*.sv")
--       add_packages("uvm")    -- any package installed with @addon/sv-devel/library
--       add_deps("counter")    -- local target using @addon/sv-devel/library
--
--   add_rules("@addon/sv-devel/library")
--   target("counter")
--       add_files("rtl/**.sv")
--       add_headerfiles("rtl/include/**.svh")
--       add_includedirs("rtl/include", {public = true})
--       add_defines("COUNTER_WIDTH=4", {public = true})
--
-- @file        rules/sv-devel/xmake.lua

rule("binary", function()
  set_extensions(".sv", ".v", ".svh", ".vh")

  -- the sources are compiled by the single simulator command, so we need
  -- this rule to accept the source files and dispatch them to on_linkcmd()
  on_buildcmd_files(function(target, batchcmds, sourcebatch, opt) end)

  on_load(function(target)
    import("@self.sim")
    sim.on_load(target)
  end)

  after_load(function(target)
    import("@self.sim")
    sim.after_load(target)
  end)

  on_linkcmd(function(target, batchcmds, opt)
    import("@self.sim")
    sim.build(target, batchcmds, opt)
  end)

  on_run(function(target)
    import("@self.sim")
    sim.run(target)
  end)

  on_test(function(target, opt)
    import("@self.sim")
    return sim.test(target, opt)
  end)
end)

rule("library", function()
  set_extensions(".sv", ".v", ".svh", ".vh")

  on_load(function(target)
    import("@self.sim")
    sim.on_library_load(target)
  end)

  after_load(function(target)
    import("@self.sim")
    sim.after_load(target)
  end)

  -- collect the installed files and the package metadata of the library
  local function _collect(sim, target, opt)
    opt = opt or {}
    local projectdir = os.projectdir()

    -- convert a project path to a path relative to the project directory
    local function relative_path(p, what)
      local absolute = path.absolute(p, projectdir)
      local relative = path.normalize(path.relative(absolute, projectdir))
      if relative == ".." or relative:startswith("../") or relative:startswith("..\\") then
        raise("sv-devel: %s '%s' must be inside the project directory", what, p)
      end
      return absolute, path.translate(relative, "/")
    end

    local files = {}
    local seen = {}
    local sources = {}

    local function add_file(file)
      local absolute, relative = relative_path(file, "file")
      local key = absolute:lower()
      if seen[key] then return end
      seen[key] = true
      if not opt.ignore_missing and not os.isfile(absolute) then
        raise("sv-devel: file '%s' not found", file)
      end
      table.insert(files, { absolute = absolute, relative = relative })
      if sim.is_source(relative) then table.insert(sources, relative) end
    end

    for _, sourcebatch in pairs(target:sourcebatches()) do
      for _, file in ipairs(table.wrap(sourcebatch.sourcefiles)) do
        add_file(file)
      end
    end

    local headerfiles = target:headerfiles()
    for _, file in ipairs(table.wrap(headerfiles)) do
      add_file(file)
    end

    local function interface_dirs(name)
      local dirs = {}
      local dirseen = {}
      for _, dir in ipairs(table.wrap(target:get(name, { interface = true }))) do
        local _, relative = relative_path(dir, "public " .. name)
        if not dirseen[relative] then
          dirseen[relative] = true
          table.insert(dirs, relative)
        end
      end
      return dirs
    end

    local defines = {}
    local defineseen = {}
    for _, define in ipairs(table.wrap(target:get("defines", { interface = true }))) do
      local value = tostring(define)
      if not defineseen[value] then
        defineseen[value] = true
        table.insert(defines, value)
      end
    end

    table.sort(sources)
    return files,
      {
        sources = sources,
        includedirs = interface_dirs("includedirs"),
        sysincludedirs = interface_dirs("sysincludedirs"),
        defines = defines,
      }
  end

  on_install(function(target)
    import("@self.sim")

    local files, metadata = _collect(sim, target)
    local installdir = target:installdir()
    for _, file in ipairs(files) do
      local dst = path.join(installdir, file.relative)
      os.mkdir(path.directory(dst))
      os.cp(file.absolute, dst)
    end
    sim.write_metadata(installdir, metadata)
  end)

  on_uninstall(function(target)
    import("@self.sim")
    import("private.action.clean.remove_files")

    local files = _collect(sim, target, { ignore_missing = true })
    local installdir = target:installdir()
    for _, file in ipairs(files) do
      remove_files(path.join(installdir, file.relative), { emptydir = true })
    end
    sim.remove_metadata(installdir)
  end)
end)
