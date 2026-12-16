-- Verify that visible prefixes follow the viewport and pending edits are coalesced.

local api = vim.api
local xmap = require("xmap")
local minimap = require("xmap.minimap")
local source = api.nvim_get_current_buf()
local delay = 100

xmap.setup({ auto_open = false, render = { throttle_ms = delay } })
vim.bo[source].filetype = "lua"
local lines = {}
for i = 1, 300 do
  lines[i] = ("local value_%d = %d"):format(i, i)
end
api.nvim_buf_set_lines(source, 0, -1, false, lines)
xmap.open()

local source_win, map_win, map_buf = minimap.state.main_winid, minimap.state.winid, minimap.state.bufnr
local function rendered(row)
  return api.nvim_buf_get_lines(map_buf, row - 1, row, false)[1]
end

api.nvim_win_set_cursor(source_win, { 150, 0 })
api.nvim_exec_autocmds("CursorMoved", { buffer = source })
vim.cmd("redraw")
assert(api.nvim_win_get_cursor(map_win)[1] == 150)
assert(rendered(150):match("^%s*0%s+·"), rendered(150))

-- Shift the viewport down and verify that repainting preserves the cursor row.
api.nvim_set_current_win(map_win)
vim.cmd("normal! zz")
api.nvim_exec_autocmds("WinScrolled", { pattern = tostring(map_win) })
local before = vim.fn.line("w0")
vim.cmd("normal! " .. string.char(5))
vim.cmd("redraw")
local scrolled_cursor = api.nvim_win_get_cursor(map_win)[1]
-- Headless Neovim does not emit WinScrolled without a screen.
api.nvim_exec_autocmds("WinScrolled", { pattern = tostring(map_win) })
local after = vim.fn.line("w0")
assert(after > before, "expected to scroll the minimap")
assert(api.nvim_win_get_cursor(map_win)[1] == scrolled_cursor)
local last = math.min(after + api.nvim_win_get_height(map_win) - 1, #lines)
local marks = api.nvim_buf_get_extmarks(map_buf, minimap.ns_syntax, { last - 1, 0 }, { last - 1, -1 }, {})
assert(#marks > 0, "expected the row revealed by scrolling to be highlighted")
local above = api.nvim_buf_get_extmarks(map_buf, minimap.ns_syntax, 0, { after - 2, -1 }, {})
assert(#above == 0, "offscreen highlights should be cleared")
local cursor_marks = api.nvim_buf_get_extmarks(map_buf, minimap.ns_cursor, 0, -1, {})
assert(#cursor_marks == 1 and cursor_marks[1][2] == scrolled_cursor - 1, "cursor highlight moved during repaint")

api.nvim_set_current_win(source_win)
local update = minimap.update
local renders = 0
minimap.update = function()
  renders = renders + 1
  update()
end

local function edit(event, text)
  api.nvim_buf_set_lines(source, 149, 150, false, { text })
  api.nvim_exec_autocmds(event, { buffer = source })
end

edit("TextChangedI", "local first = 1")
edit("TextChangedP", "local latest = 2")
assert(renders == 0, "expected editor events to defer rendering")
assert(vim.wait(delay * 5, function()
  return renders > 0
end, 5))
assert(rendered(150):match("local latest"), rendered(150))
assert(renders == 1, "expected a single render for both edits")

edit("TextChangedI", "local pending = 3")
xmap.close()
vim.wait(delay * 2, function()
  return renders > 1
end, 5)
assert(renders == 1, "closing the minimap should cancel a pending render")

print("OK: viewport highlighting and edit debounce")
vim.cmd("qa!")
