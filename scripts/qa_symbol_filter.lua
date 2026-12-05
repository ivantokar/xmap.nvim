-- Guard the session-scoped symbol filter.

local function assert_true(cond, message)
  if not cond then
    error(message)
  end
end

local xmap = require("xmap")
local minimap = require("xmap.minimap")

local function minimap_text()
  return table.concat(vim.api.nvim_buf_get_lines(minimap.state.bufnr, 0, -1, false), "\n")
end

vim.cmd("silent edit test.swift")
xmap.open()
assert_true(minimap_text():find("func ", 1, true), "func should be visible by default")

xmap.symbols.disable("functions")
assert_true(not minimap_text():find("func ", 1, true), "func should be hidden after disable")
assert_true(xmap.symbols.is_filtered(), "expected filtered state")
assert_true(xmap.get_config().symbol_filter.functions == true, "persistent config must not change")

xmap.symbols.toggle("functions")
assert_true(minimap_text():find("func ", 1, true), "func should return after toggle")

xmap.symbols.disable_all()
xmap.symbols.reset()
assert_true(not xmap.symbols.is_filtered(), "reset should clear session filter")
assert_true(minimap_text():find("func ", 1, true), "func visible after reset")

local ok = pcall(xmap.symbols.toggle, "bogus")
assert_true(not ok, "unknown group should error")

vim.cmd("XmapSymbols")
local ui_win = vim.api.nvim_get_current_win()
assert_true(vim.api.nvim_win_get_config(ui_win).relative == "editor", "UI should be a float")
vim.api.nvim_feedkeys(vim.keycode("<Space>"), "x", false)
assert_true(not xmap.symbols.is_enabled("functions"), "<Space> should toggle Functions")
vim.api.nvim_feedkeys("r", "x", false)
assert_true(xmap.symbols.is_enabled("functions"), "r should reset")
vim.api.nvim_feedkeys("q", "x", false)
assert_true(not vim.api.nvim_win_is_valid(ui_win), "q should close the UI")

-- Comments and markers can be hidden independently. Use a dedicated buffer so the fixture is explicit.
vim.cmd("silent enew")
vim.bo.filetype = "swift"
vim.api.nvim_buf_set_lines(0, 0, -1, false, {
  "// TODO: marker line",
  "// plain comment line",
  "func a() {}",
})
xmap.refresh()
vim.wait(200, function()
  return minimap.state.main_bufnr == vim.api.nvim_get_current_buf()
end, 10)
xmap.symbols.reset()
xmap.update_config({})
minimap.update()
assert_true(minimap_text():find("marker line", 1, true), "marker should show by default")
assert_true(minimap_text():find("plain comment", 1, true), "comment should show by default")
xmap.symbols.disable("markers")
assert_true(not minimap_text():find("marker line", 1, true), "markers should be hidden")
assert_true(minimap_text():find("plain comment", 1, true), "comments should stay when only markers hidden")
xmap.symbols.enable("markers")
xmap.symbols.disable("comments")
assert_true(not minimap_text():find("plain comment", 1, true), "comments should be hidden")
assert_true(minimap_text():find("marker line", 1, true), "markers should stay when only comments hidden")
xmap.symbols.reset()

-- The configured hotkey must open the same window.
local map = vim.fn.maparg(xmap.get_config().keymaps.symbols, "n", false, true)
assert_true(map and map.callback, "symbols keymap should be registered")
map.callback()
assert_true(vim.api.nvim_win_get_config(0).relative == "editor", "hotkey should open the symbols window")
vim.api.nvim_feedkeys("q", "x", false)

print("qa_symbol_filter OK")
