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
-- SystemVerilog IP manifest support
--
-- An IP package exposes its SystemVerilog sources by convention:
--
--   - if `<installdir>/sv.lua` exists, it is the authoritative manifest:
--
--       return {
--           files       = { "rtl/**.sv", "rtl/**.svh" },
--           includedirs = { "rtl/include" },
--           defines     = { "AXI_WIDTH=32" }
--       }
--
--     all paths are relative to the package installdir
--
--   - otherwise the installdir is scanned for **.sv/**.v files, and the
--     directories of all **.svh/**.vh files are added to the include dirs
--
-- @file        manifest.lua

import("core.base.hashset")

-- the file extensions we handle
local _SOURCE_EXTS = {".sv", ".v"}
local _HEADER_EXTS = {".svh", ".vh"}

-- the directories which never contain synthesisable ip sources
local _SKIP_DIRS = hashset.of("test", "tests", "tb", "testbench", "testbenches",
                              "sim", "sims", "verif", "verification",
                              "example", "examples", "doc", "docs", "bench", "benches")

-- the file name patterns which look like testbenches
local _SKIP_BASENAMES = {"^tb_", "^tb%.", "_tb%.", "_tb$", "^test_", "_test%.", "_test$"}

function _extset(exts)
    local set = hashset.new()
    for _, ext in ipairs(exts) do
        set:insert(ext)
    end
    return set
end

local _SOURCE_SET = _extset(_SOURCE_EXTS)
local _HEADER_SET = _extset(_HEADER_EXTS)

-- is the given path inside a directory which should be skipped?
function _is_skipped(file, installdir)
    local relative = file
    if installdir and file:startswith(installdir) then
        relative = file:sub(#installdir + 1)
    end
    for _, part in ipairs(path.split(relative)) do
        if part ~= ".." and _SKIP_DIRS:has(part:lower()) then
            return true
        end
    end
    local basename = path.basename(file):lower()
    for _, pattern in ipairs(_SKIP_BASENAMES) do
        if basename:find(pattern) then
            return true
        end
    end
    return false
end

-- make an absolute path from the given directory and possibly relative path
function _absolute(dir, p)
    if path.is_absolute(p) then
        return path.normalize(p)
    end
    return path.normalize(path.join(dir, p))
end

-- expand the given patterns (globs or plain paths) in the given directory
function _expand(dir, patterns)
    local files = {}
    for _, pattern in ipairs(table.wrap(patterns)) do
        if pattern:find("[*?%[]") then
            table.join2(files, os.files(_absolute(dir, pattern)))
        else
            table.insert(files, _absolute(dir, pattern))
        end
    end
    return files
end

-- classify the given files into sources and header directories
--
-- @param files       the files to classify
-- @param installdir  the installdir of the package
-- @param filter      whether to skip the test/doc files (for the fallback scan)
--
function _classify(files, installdir, filter)
    local sources = {}
    local incdirs = {}
    local seen = hashset.new()
    for _, file in ipairs(files) do
        if os.isfile(file) and (not filter or not _is_skipped(file, installdir)) then
            local ext = path.extension(file):lower()
            if _SOURCE_SET:has(ext) then
                local key = file:lower()
                if not seen:has(key) then
                    seen:insert(key)
                    table.insert(sources, file)
                end
            elseif _HEADER_SET:has(ext) then
                table.insert(incdirs, path.directory(file))
            end
        end
    end
    table.sort(sources)
    return sources, table.unique(incdirs)
end

-- scan the package installdir for systemverilog sources
function _scan(installdir)
    local files = {}
    for _, pattern in ipairs({"**.sv", "**.v", "**.svh", "**.vh"}) do
        table.join2(files, os.files(path.join(installdir, pattern)))
    end
    return _classify(files, installdir, true)
end

-- load the manifest of the given package,
-- returns {files = ..., includedirs = ..., defines = ..., manifest = true/false}
--
-- @param package   the package instance
-- @return          the ip info or nil if the package provides no systemverilog sources
--
-- we can only deserialize a lua table in the sandbox, so we need to strip
-- the leading comments and the optional `return` keyword of the manifest
--
function _sanitize(data)
    data = data:gsub("^\239\187\191", "")
    while true do
        local stripped = data:gsub("^%s+", "")
        stripped = stripped:gsub("^%-%-[^\n]*\n?", "")
        if stripped == data then
            break
        end
        data = stripped
    end
    data = data:gsub("^return%s+", "")
    return data
end

function load(package)
    local installdir = package:installdir()
    if not installdir or not os.isdir(installdir) then
        return nil
    end

    local files, incdirs, defines
    local manifest = false
    local manifestfile = path.join(installdir, "sv.lua")
    if os.isfile(manifestfile) then
        local data, readerrors = io.readfile(manifestfile)
        if not data then
            raise("cannot read systemverilog manifest %s: %s", manifestfile, tostring(readerrors))
        end
        local info, errors = string.deserialize(_sanitize(data))
        if type(info) ~= "table" then
            raise("invalid systemverilog manifest %s: %s", manifestfile, tostring(errors or "expect a lua table"))
        end
        manifest = true
        files, incdirs = _classify(_expand(installdir, info.files), installdir, false)
        table.join2(incdirs, _expand(installdir, info.includedirs))
        incdirs = table.unique(incdirs)
        defines = {}
        for _, define in ipairs(table.wrap(info.defines)) do
            table.insert(defines, tostring(define))
        end
    else
        files, incdirs = _scan(installdir)
        defines = {}
    end

    if #files == 0 then
        return nil
    end

    return {
        manifest = manifest,
        files = files,
        includedirs = incdirs,
        defines = defines
    }
end
