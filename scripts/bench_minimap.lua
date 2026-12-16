-- Measure minimap update functions on generated Lua files with 40% symbol density.
-- Run from the repository root:
-- nvim --headless -u NONE --cmd 'set runtimepath^=.' -l scripts/bench_minimap.lua
-- Set XMAP_BENCHMARK_CSV to save the 15 samples at each size to a CSV file.

local api = vim.api
local uv = vim.uv or vim.loop
local xmap = require("xmap")
local minimap = require("xmap.minimap")

local function run()
  local function measure(samples, fn)
    local start = uv.hrtime()
    fn()
    samples[#samples + 1] = (uv.hrtime() - start) / 1e6
  end

  local function median(samples)
    table.sort(samples)
    return samples[math.ceil(#samples / 2)]
  end

  local csv_path = os.getenv("XMAP_BENCHMARK_CSV")
  local csv
  if csv_path then
    assert(not uv.fs_stat(csv_path), "benchmark output already exists: " .. csv_path)
    csv = assert(io.open(csv_path, "w"))
    csv:write("source_lines,minimap_entries,iteration,edit_ms,cursor_ms\n")
  end

  xmap.setup()
  print("lines  entries  edit_ms  cursor_ms")
  for _, count in ipairs({ 1000, 5000, 20000 }) do
    vim.cmd("enew!")
    local buf = api.nvim_get_current_buf()
    vim.bo[buf].filetype = "lua"
    local lines = {}
    for i = 1, count, 5 do
      lines[i] = ("local function f%d()"):format(i)
      lines[i + 1] = "  local value = 1"
      lines[i + 2] = "  value = value + 1"
      lines[i + 3] = "end"
      lines[i + 4] = ""
    end
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    xmap.open()
    assert(minimap.state.main_bufnr == buf, "minimap did not attach")
    local win = minimap.state.main_winid
    assert(api.nvim_win_is_valid(win), "source window missing")
    local entries = #minimap.state.line_mapping
    assert(entries == count * 2 / 5, "unexpected number of minimap entries")
    local edits, moves = {}, {}
    for i = 1, 18 do
      local line = math.floor(count * i / 19)
      api.nvim_win_set_cursor(win, { line, 0 })
      measure(moves, minimap.update_relative_only)
      api.nvim_buf_set_lines(buf, 1, 2, false, { ("  local value = %d"):format(i) })
      measure(edits, minimap.update)
      if i <= 3 then
        edits, moves = {}, {}
      elseif csv then
        csv:write(("%d,%d,%d,%.6f,%.6f\n"):format(count, entries, i - 3, edits[#edits], moves[#moves]))
      end
    end
    print(("%5d %8d %8.1f %10.1f"):format(count, entries, median(edits), median(moves)))
    xmap.close()
  end
  if csv then
    assert(csv:close())
  end
end

local ok, err = xpcall(run, debug.traceback)
if not ok then
  io.stderr:write(err .. "\n")
  vim.cmd("cquit")
end
vim.cmd("qa!")
