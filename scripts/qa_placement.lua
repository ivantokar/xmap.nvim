-- PURPOSE:
-- - Guard minimap placement beside the active split.

local function assert_eq(actual, expected, message)
  if actual ~= expected then
    error(string.format("%s (expected %s, got %s)", message, tostring(expected), tostring(actual)))
  end
end

local xmap = require("xmap")
local minimap = require("xmap.minimap")

vim.cmd("silent edit test.lua")
local win_a = vim.api.nvim_get_current_win()
vim.cmd("silent vsplit test.swift")
local win_b = vim.api.nvim_get_current_win()
vim.cmd("silent vsplit test.lua")
local win_c = vim.api.nvim_get_current_win()
-- layout: c | b | a ; focus the middle window
vim.api.nvim_set_current_win(win_b)
xmap.open()

local function neighbor_right(win)
  local pos = vim.fn.win_screenpos(win)
  return pos[2] + vim.api.nvim_win_get_width(win) + 1
end

assert_eq(vim.fn.win_screenpos(minimap.state.winid)[2], neighbor_right(win_b), "minimap not beside active split")

vim.api.nvim_set_current_win(win_c)
vim.wait(300, function()
  return vim.fn.win_screenpos(minimap.state.winid)[2] == neighbor_right(win_c)
end, 10)
assert_eq(vim.fn.win_screenpos(minimap.state.winid)[2], neighbor_right(win_c), "minimap did not relocate")
local count = 0
for _, w in ipairs(vim.api.nvim_list_wins()) do
  if vim.api.nvim_win_get_buf(w) == minimap.state.bufnr then count = count + 1 end
end
assert_eq(count, 1, "expected exactly one minimap window")
print("qa_placement OK")
vim.cmd("qa!")
