-- j1: indent lambda bodies relative to the statement, not the open paren
vim.opt_local.cinoptions:append("j1")

-- Compile this file with g++ into an executable next to it, named without .cpp
-- (foo.cpp -> foo). Errors and warnings go to the quickfix list; it opens only on errors.
local std = "-std=c++17"
local warnings = { "-Wall", "-Wextra", "-Wshadow" }

-- Precompiled bits/stdc++.h for <leader>b (about 3x faster compiles). g++ uses
-- ~/.cache/pch/bits/stdc++.h.gch in place of the header, but only when the flags match,
-- so it is built with the same flags. Built on first use, and again after a g++ update
-- or a change to these flags (the stamp file records both).
local pch_dir = vim.fn.expand("~/.cache/pch")
local pch_flags = { std, "-O2" }
local pch_building = false

-- Which kind of build (label, "" or " (debug)") last wrote each executable, this nvim session.
-- Kept across buffers, since ftplugin files run once per C++ buffer.
vim.g.cpp_last_build = vim.g.cpp_last_build or {}

local function run(cmd)
  return vim.trim(vim.system(cmd, { text = true }):wait().stdout or "")
end

-- Makes sure the precompiled header is current, then calls done().
local function ensure_pch(done)
  local gch = pch_dir .. "/bits/stdc++.h.gch"
  local stamp_file = pch_dir .. "/stamp"
  local stamp = vim.split(run({ "g++", "--version" }), "\n")[1] .. " | " .. table.concat(pch_flags, " ")
  local ok, old = pcall(vim.fn.readfile, stamp_file)
  if vim.uv.fs_stat(gch) and ok and old[1] == stamp then
    return done()
  end

  local header = ("/usr/include/c++/%s/%s/bits/stdc++.h"):format(run({ "g++", "-dumpversion" }), run({ "g++", "-dumpmachine" }))
  if not vim.uv.fs_stat(header) then
    vim.notify("bits/stdc++.h not found; compiling without the precompiled header", vim.log.levels.WARN)
    return done()
  end

  pch_building = true
  vim.fn.mkdir(pch_dir .. "/bits", "p")
  vim.notify("Building precompiled header (once per g++ update)...")
  local cmd = vim.list_extend({ "g++" }, pch_flags)
  vim.list_extend(cmd, { "-x", "c++-header", header, "-o", gch .. ".tmp" })
  vim.system(cmd, { text = true }, vim.schedule_wrap(function(res)
    pch_building = false
    if res.code == 0 then
      os.rename(gch .. ".tmp", gch) -- only replace the old one once the new one is complete
      vim.fn.writefile({ stamp }, stamp_file)
    else
      os.remove(gch .. ".tmp")
      vim.notify("Precompiled header build failed; compiling without it", vim.log.levels.WARN)
    end
    done()
  end))
end

-- on_built(exe), if given, runs after a successful compile.
local function compile(flags, label, use_pch, on_built)
  if pch_building then
    vim.notify("Still building the precompiled header, try again in a few seconds", vim.log.levels.WARN)
    return
  end
  vim.cmd("write")
  local src = vim.api.nvim_buf_get_name(0)
  local exe = vim.fn.fnamemodify(src, ":r")
  local name = vim.fn.fnamemodify(exe, ":t")
  local cmd = vim.list_extend({ "g++", std }, flags)
  vim.list_extend(cmd, warnings)
  if use_pch then
    vim.list_extend(cmd, { "-I", pch_dir })
  end
  vim.list_extend(cmd, { src, "-o", exe })

  local function build()
    vim.notify("Compiling " .. name .. label .. "...")
    vim.system(
      cmd,
      { text = true },
      vim.schedule_wrap(function(res)
        local lines = vim.split(res.stderr or "", "\n", { trimempty = true })
        vim.fn.setqflist({}, " ", { title = "g++ " .. name, lines = lines, efm = vim.o.errorformat })
        if res.code ~= 0 then
          vim.notify("Compile failed: " .. name, vim.log.levels.ERROR)
          vim.cmd("copen")
        elseif #lines > 0 then
          vim.notify("Built " .. name .. label .. " with warnings (:copen)", vim.log.levels.WARN)
        else
          vim.notify("Built " .. name .. label)
        end
        if res.code == 0 then
          local builds = vim.g.cpp_last_build
          builds[exe] = label
          vim.g.cpp_last_build = builds
        end
        if res.code == 0 and on_built then
          on_built(exe)
        end
      end)
    )
  end

  if use_pch then
    ensure_pch(build)
  else
    build()
  end
end

-- <leader>b: normal build. -O2 like most judges; uses the precompiled header
vim.keymap.set("n", "<leader>b", function()
  compile({ "-O2" }, "", true)
end, { buffer = true, desc = "Compile to executable" })

-- <leader>B: debug build for runtime errors and unexplained wrong answers. Stops with a report
-- on out-of-bounds access (also v[i] on vectors), integer overflow and use of freed memory.
-- Slower to compile and run (its flags don't match the precompiled header). Same executable name.
vim.keymap.set("n", "<leader>B", function()
  compile({ "-g", "-fsanitize=address,undefined", "-D_GLIBCXX_DEBUG" }, " (debug)", false)
end, { buffer = true, desc = "Compile to executable (debug checks)" })

-- <leader>r: normal build, then run it in the floating terminal with the clipboard as input
-- (copy a sample from the website first). The build is skipped if the executable is newer
-- than the file and wasn't made by <leader>B. Shows the first lines of the input it used.
-- Runs in the terminal as it is, so earlier runs stay above.
-- Compile errors go to the quickfix list instead, and nothing runs.
local function run_in_terminal(exe)
  local term = require("core.terminal").term
  if not term then
    vim.notify("The toggleterm terminal isn't set up", vim.log.levels.ERROR)
    return
  end
  if not term:is_open() then
    term:open(nil, "float")
  end
  -- The script does the work so the command shown in the terminal stays short.
  -- The leading space keeps it out of bash history (HISTCONTROL=ignoreboth).
  local script = vim.fn.fnamemodify(vim.fn.stdpath("config") .. "/scripts/run_clipboard.sh", ":~")
  term:send(" " .. script .. " " .. vim.fn.shellescape(exe))
end

vim.keymap.set("n", "<leader>r", function()
  vim.cmd("update") -- save only if changed, so an unchanged file keeps its timestamp
  local src = vim.api.nvim_buf_get_name(0)
  local exe = vim.fn.fnamemodify(src, ":r")
  local src_stat, exe_stat = vim.uv.fs_stat(src), vim.uv.fs_stat(exe)
  local newer = exe_stat and src_stat
    and (exe_stat.mtime.sec > src_stat.mtime.sec
      or (exe_stat.mtime.sec == src_stat.mtime.sec and exe_stat.mtime.nsec >= src_stat.mtime.nsec))
  -- Recompile if the last build of it in this session was the debug one
  if newer and vim.g.cpp_last_build[exe] ~= " (debug)" then
    run_in_terminal(exe)
  else
    compile({ "-O2" }, "", true, run_in_terminal)
  end
end, { buffer = true, desc = "Compile and run (clipboard input)" })
