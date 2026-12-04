-- PURPOSE:
-- - Lazily load and cache language providers by filetype (`lua/xmap/lang/<filetype>.lua`).
-- PROVIDER CONTRACT (a provider is a plain table):
--   default_symbol_keywords   string[]  keywords shown by default (allowlist for `parse_symbol`).
--   default_highlight_keywords string[] keywords that get highlighted.
--   parse_symbol(trimmed, line_nr, all_lines) -> { keyword, capture_type, display, icon? } | nil
--       `capture_type` is one of "function" | "method" | "class" | "variable" (icon + highlight lookup).
--   is_comment_line(trimmed) -> truthy | falsy
--   render_comment(line, line_nr, all_lines) -> { kind = "marker"|"comment"|"commented_symbol", ... } | nil
--   get_queries() / get_query()   Tree-sitter query string(s), richest first (optional).
-- ADDING A LANGUAGE:
-- - Create the provider file, add the filetype to `DEFAULT_FILETYPES` in `xmap.config`,
--   add a sample file + a case in `scripts/qa_smoke_languages.lua`, and map new keywords
--   to a group in `xmap.symbol_filter` if the filter should control them.
-- CONSTRAINTS:
-- - Cache misses too, so repeated unsupported lookups stay cheap.

local M = {}

local providers = {}

local function load_provider(filetype)
  if type(filetype) ~= "string" or filetype == "" then
    return nil
  end
  local ok, mod = pcall(require, "xmap.lang." .. filetype)
  if not ok or type(mod) ~= "table" then
    return nil
  end

  return mod
end
function M.get(filetype)
  if providers[filetype] ~= nil then
    return providers[filetype] or nil
  end

  local provider = load_provider(filetype)
  providers[filetype] = provider or false
  return provider
end
function M.supports(filetype)
  return M.get(filetype) ~= nil
end

return M
