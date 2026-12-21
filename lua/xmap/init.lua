-- Public entry point, `require("xmap")`. Provides setup, open/close/toggle/focus/refresh,
-- diagnostics, and `M.symbols` (the session symbol filter, see `xmap.symbol_filter`).
--
-- Calling any API function before `setup()` runs `setup()` with defaults, so the plugin also
-- works with zero configuration. `setup()` can safely be called again (for example on config
-- reload): every autocommand is created in a cleared augroup, so handlers never pile up.
--
-- This file only wires modules together. Window and rendering logic lives in `xmap.minimap`.

local M = {}
local config = require("xmap.config")
local highlight = require("xmap.highlight")
local treesitter = require("xmap.treesitter")
local minimap = require("xmap.minimap")
local navigation = require("xmap.navigation")
local symbol_filter = require("xmap.symbol_filter")
M._initialized = false
M.symbols = symbol_filter
function M.setup(opts)
  config.setup(opts or {})
  highlight.setup()
  treesitter.setup()
  M.setup_global_keymaps()
  M.setup_auto_open()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("XmapColorScheme", { clear = true }),
    pattern = "*",
    callback = function()
      highlight.refresh()
    end,
  })

  M._initialized = true
end
function M.setup_global_keymaps()
  local opts = config.get()
  if opts.keymaps.toggle then
    vim.keymap.set("n", opts.keymaps.toggle, function()
      M.toggle()
    end, { silent = true, desc = "Toggle Xmap minimap" })
  end
  if opts.keymaps.symbols then
    vim.keymap.set("n", opts.keymaps.symbols, function()
      symbol_filter.open_ui()
    end, { silent = true, desc = "Xmap symbol filter" })
  end
  if opts.keymaps.focus then
    vim.keymap.set("n", opts.keymaps.focus, function()
      M.focus()
    end, { silent = true, desc = "Focus Xmap minimap" })
  end
end
function M.setup_auto_open()
  local opts = config.get()
  local group = vim.api.nvim_create_augroup("XmapAutoOpen", { clear = true })

  if not opts.auto_open then
    return
  end
  vim.api.nvim_create_autocmd({ "BufEnter", "FileType" }, {
    group = group,
    pattern = "*",
    callback = function()
      local filetype = vim.bo.filetype
      if config.is_filetype_supported(filetype) then
        if not minimap.is_open() then
          M.open()
        end
      end
    end,
  })
end
function M.open()
  if not M._initialized then
    M.setup()
  end

  minimap.open()
end
function M.close()
  minimap.close()
end
function M.toggle()
  if not M._initialized then
    M.setup()
  end

  minimap.toggle()
end
function M.refresh()
  if minimap.is_open() then
    minimap.update()
  end
end
function M.focus()
  if not M._initialized then
    M.setup()
  end
  if not (minimap.is_open() and minimap.state.winid and vim.api.nvim_win_is_valid(minimap.state.winid)) then
    M.open()
  end
  if not (minimap.is_open() and minimap.state.winid and vim.api.nvim_win_is_valid(minimap.state.winid)) then
    return
  end

  navigation.focus_minimap(minimap.state.winid)
end
function M.is_open()
  return minimap.is_open()
end
function M.get_config()
  return config.get()
end
function M.update_config(opts)
  local current = config.get()
  config.options = vim.tbl_deep_extend("force", current, opts or {})
  if minimap.is_open() then
    M.refresh()
  end
end
function M.diagnose()
  -- Print enough parser/query state to debug Tree-sitter mismatches.
  local bufnr = vim.api.nvim_get_current_buf()
  local filetype = vim.bo[bufnr].filetype
  local ts_lang = filetype
  if vim.treesitter and vim.treesitter.language and vim.treesitter.language.get_lang then
    ts_lang = vim.treesitter.language.get_lang(filetype) or filetype
  end
  
  print("=== xmap.nvim Diagnostics ===")
  print("Filetype: " .. filetype)
  print("Tree-sitter language: " .. ts_lang)
  print("Built-in Tree-sitter available: " .. tostring(treesitter.available))
  local parser = vim.treesitter.get_parser(bufnr, nil, { error = false })
  print("Tree-sitter parser for " .. filetype .. ": " .. tostring(parser ~= nil))
  
  if not parser then
    print("ERROR: No parser found for " .. filetype)
    print("Install with: :TSInstall " .. ts_lang)
    return
  end
  local ok, trees = pcall(function() return parser:parse() end)
  print("Parse successful: " .. tostring(ok))
  
  if not ok or not trees or #trees == 0 then
    print("ERROR: Failed to parse buffer")
    return
  end
  local treesitter = require("xmap.treesitter")
  local nodes = treesitter.get_structural_nodes(bufnr, filetype)
  print("Structural nodes found: " .. #nodes)

  if #nodes > 0 then
    print("\nStructural nodes detected by query:")
    for i = 1, math.min(10, #nodes) do
      local node = nodes[i]
      print(string.format("  Line %d: %s -> @%s", node.start_line + 1, node.node:type(), node.type))
    end
  else
    print("\nNo structural nodes found!")
    print("This might mean:")
    print("  1. The Tree-sitter query doesn't match any nodes")
    print("  2. The parser node names are different")
    print("  3. The buffer is empty or has no structural elements")
    print("\nSearching entire tree for function/property declarations:")
    local function find_declarations(node, depth)
      if depth > 10 then return end

      local node_type = node:type()
      if node_type:match("function") or node_type:match("property") or
         node_type:match("method") or node_type:match("init") or
         node_type:match("variable") or node_type:match("constant") then
        local start_row = node:start()
        print(string.format("  Line %d: %s", start_row + 1, node_type))
      end
      for i = 0, node:child_count() - 1 do
        local child = node:child(i)
        if child then
          find_declarations(child, depth + 1)
        end
      end
    end

    find_declarations(trees[1]:root(), 0)
    print("\nTree root type: " .. trees[1]:root():type())
    local root = trees[1]:root()
    print("Root has " .. root:child_count() .. " children")
    if root:child_count() > 0 then
      print("\nAll child node types (showing up to 20):")
      for i = 0, math.min(19, root:child_count() - 1) do
        local child = root:child(i)
        if child then
          local start_row = child:start()
          print(string.format("  Line %d: %s (has %d children)", start_row + 1, child:type(), child:child_count()))
          if child:type():match("declaration") and child:child_count() > 0 then
            print("    Children of " .. child:type() .. ":")
            for j = 0, math.min(9, child:child_count() - 1) do
              local grandchild = child:child(j)
              if grandchild then
                local gc_row = grandchild:start()
                print(string.format("      Line %d: %s", gc_row + 1, grandchild:type()))
              end
            end
          end
        end
      end
    end
  end
  
  print("=== End Diagnostics ===")
end
M.version = "0.10.0"

return M
