
-- Verify that bundled providers open and close the minimap cleanly.

local function assert_true(value, message)
  if not value then
    error(message)
  end
end

local xmap = require("xmap")
local minimap = require("xmap.minimap")

local cases = {
	{ path = "test.lua", filetype = "lua" },
	{ path = "test.swift", filetype = "swift" },
	{ path = "test.ts", filetype = "typescript" },
	{ path = "test.tsx", filetype = "typescriptreact" },
	{ path = "test.rs", filetype = "rust" },
	{ path = "test.java", filetype = "java" },
	{ path = "test.kt", filetype = "kotlin" },
	{ path = "build.gradle.kts", filetype = "kotlin" },
	{ path = "build.gradle", filetype = "groovy" },
	{ path = "test.c", filetype = "c" },
	{ path = "test.cpp", filetype = "cpp" },
	{ path = "test.c", filetype = "h" },
	{ path = "test.cpp", filetype = "hpp" },
}

for _, case in ipairs(cases) do
  vim.cmd("silent edit " .. case.path)
  vim.bo.filetype = case.filetype

  xmap.open()
  vim.wait(100, function()
    return minimap.state.is_open
  end, 10)

  local current_buf = vim.api.nvim_get_current_buf()
  assert_true(minimap.state.is_open, "minimap did not open for " .. case.filetype)
  assert_true(minimap.state.main_bufnr == current_buf, "main buffer mismatch for " .. case.filetype)

  xmap.close()
  vim.wait(100, function()
    return not minimap.state.is_open
  end, 10)

  assert_true(not minimap.state.is_open, "minimap did not close for " .. case.filetype)
end

print("OK: xmap smoke checks passed for all bundled languages")
vim.cmd("qa!")
