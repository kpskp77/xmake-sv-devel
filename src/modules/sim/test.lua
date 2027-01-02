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
-- SystemVerilog simulation test runner for `xmake test`
--
-- @file        modules/sim/test.lua

import("core.base.option")
import("private.action.run.runenvs")

local run_impl = import("@self.sim.run", { anonymous = true })

-- keep only the lines matching the given Lua pattern
local function _filter_lines(data, pattern)
  local lines = {}
  for line in tostring(data or ""):gmatch("[^\r\n]*") do
    if line ~= "" and line:match(pattern) then table.insert(lines, line) end
  end
  if #lines == 0 then return "" end
  return table.concat(lines, "\n")
end

-- load expected outputs from files (relative to the target scriptdir)
local function _load_output_files(target, files, opt)
  files = table.wrap(files)
  if #files == 0 then return {} end
  local scriptdir = target and target:scriptdir() or nil
  local outputs = {}
  for _, file in ipairs(files) do
    local filepath = path.absolute(file, scriptdir)
    if not os.isfile(filepath) then raise("file not found: %s", filepath) end
    local data = io.readfile(filepath)
    if opt.trim_output and data then data = data:trim() end
    table.insert(outputs, data)
  end
  return outputs
end

-- match output against pass/fail patterns; returns passed, errors
local function _match_outputs(data, pass_patterns, fail_patterns, opt, errors, label)
  local passed
  for _, pass_output in ipairs(pass_patterns) do
    if opt.plain then
      if pass_output == data then
        passed = true
        break
      end
    elseif data:match("^" .. pass_output .. "$") then
      passed = true
      break
    end
  end
  for _, fail_output in ipairs(fail_patterns) do
    local matched
    if opt.plain then
      matched = fail_output == data
    else
      matched = data:match("^" .. fail_output .. "$") ~= nil
    end
    if matched then
      passed = false
      if not errors or #errors == 0 then
        errors =
          string.format("matched failed %s output: ${color.failure}%s${clear}", label, fail_output)
        local actual_output = data
        if not option.get("diagnosis") then
          actual_output = data:sub(1, 64)
          if #data > #actual_output then actual_output = actual_output .. "..." end
        end
        errors = errors .. ", actual output: ${color.failure}" .. actual_output
      end
      break
    end
  end
  if passed == nil then
    if #pass_patterns == 0 then
      passed = true
    else
      passed = false
      if not errors or #errors == 0 then
        errors = string.format(
          "not matched passed %s output: ${color.success}%s${clear}",
          label,
          table.concat(pass_patterns, ", ")
        )
        local actual_output = data
        if not option.get("diagnosis") then
          actual_output = data:sub(1, 64)
          if #data > #actual_output then actual_output = actual_output .. "..." end
        end
        errors = errors .. ", actual output: ${color.failure}" .. actual_output
      end
    end
  end
  return passed, errors
end

-- run one test target, mirroring xmake's built-in test runner plus
-- simulator-specific output/log handling
function test(target, opt)
  opt = opt or {}

  -- results may have been computed during build
  if opt.build_should_fail or opt.build_should_pass then
    if opt.errors then vprint(opt.errors) end
    return opt.passed
  end

  -- get run environments
  local envs = opt.runenvs
  if not envs then
    local addenvs, setenvs = run_impl.envs(target)
    envs = runenvs.join(addenvs, setenvs)
  end

  local rundir = opt.rundir and path.absolute(opt.rundir) or target:rundir()
  os.mkdir(rundir)

  local autogendir = path.join(target:autogendir(), "tests")
  os.mkdir(autogendir)
  local logname = (opt.name or target:name()):gsub("[/\\>=<|%*]", "_")
  local outfile = path.absolute(path.join(autogendir, logname .. ".out"))
  local errfile = path.absolute(path.join(autogendir, logname .. ".err"))
  if opt.realtime_output then
    outfile = nil
    errfile = nil
    assert(
      not opt.pass_outputs
        and not opt.fail_outputs
        and not opt.pass_output_files
        and not opt.fail_output_files
        and not opt.pass_stderr_outputs
        and not opt.fail_stderr_outputs
        and not opt.pass_stderr_files
        and not opt.fail_stderr_files,
      "add_tests(%s): we cannot check outputs in real output mode",
      opt.name
    )
  else
    os.tryrm(outfile)
    os.tryrm(errfile)
  end

  local should_fail = opt.should_fail or false
  local ok, syserrors = run_impl.exec(target, opt.runargs or target:get("runargs"), {
    try = true,
    timeout = opt.run_timeout,
    curdir = rundir,
    envs = envs,
    stdout = outfile,
    stderr = errfile,
  })
  local outdata = (outfile and os.isfile(outfile)) and io.readfile(outfile) or ""
  local errdata = (errfile and os.isfile(errfile)) and io.readfile(errfile) or ""
  if outdata and #outdata > 0 then opt.stdout = outdata end
  if errdata and #errdata > 0 then opt.stderr = errdata end

  local errors
  local file_missing
  if ok ~= 0 then
    if ok ~= nil then
      if syserrors then
        errors =
          string.format("run %s failed, exit code: %d, exit error: %s", opt.name, ok, syserrors)
      else
        errors = string.format("run %s failed, exit code: %d", opt.name, ok)
      end
    else
      errors = string.format(
        "run %s failed, exit error: %s",
        opt.name,
        syserrors and syserrors or "unknown reason"
      )
    end
  end
  if outfile then os.tryrm(outfile) end
  if errfile then os.tryrm(errfile) end

  local passed
  if ok ~= 0 then passed = false end
  if ok == 0 then
    -- primary output: captured stdout, or a log file written by the simulator
    local matchdata = outdata
    if opt.output_file then
      local filepath = path.absolute(opt.output_file, rundir)
      if os.isfile(filepath) then
        matchdata = io.readfile(filepath) or ""
      else
        file_missing = string.format("output file not found: %s", filepath)
        matchdata = ""
      end
    end
    if opt.filter then matchdata = _filter_lines(matchdata, opt.filter) end
    if opt.trim_output then matchdata = matchdata:trim() end

    local match_errdata = errdata
    if opt.stderr_filter then match_errdata = _filter_lines(match_errdata, opt.stderr_filter) end
    if opt.trim_output then match_errdata = match_errdata:trim() end

    local pass_outputs = table.wrap(opt.pass_outputs)
    local fail_outputs = table.wrap(opt.fail_outputs)
    table.join2(pass_outputs, _load_output_files(target, opt.pass_output_files, opt))
    table.join2(fail_outputs, _load_output_files(target, opt.fail_output_files, opt))

    local pass_stderr = table.wrap(opt.pass_stderr_outputs)
    local fail_stderr = table.wrap(opt.fail_stderr_outputs)
    table.join2(pass_stderr, _load_output_files(target, opt.pass_stderr_files, opt))
    table.join2(fail_stderr, _load_output_files(target, opt.fail_stderr_files, opt))

    if file_missing then
      passed = false
      errors = file_missing
    else
      passed, errors = _match_outputs(matchdata, pass_outputs, fail_outputs, opt, errors, "")
      local stderr_passed, stderr_errors =
        _match_outputs(match_errdata, pass_stderr, fail_stderr, opt, errors, "stderr ")
      if not stderr_passed then
        passed = false
        if stderr_errors and #stderr_errors > 0 then errors = stderr_errors end
      elseif errors and #errors == 0 then
        errors = stderr_errors
      end
    end
  end

  if should_fail then
    if not passed then
      passed = true
      errors = nil
    else
      passed = false
      local extra_info = string.format("Test %s unexpectedly passed (should fail)", opt.name)
      if errors and #errors > 0 then
        errors = errors .. "\n" .. extra_info
      else
        errors = extra_info
      end
    end
  end

  if errors and #errors > 0 then opt.errors = errors end

  return passed
end
