-- Loads language providers on demand and caches them by filetype
-- (`lua/xmap/lang/<filetype>.lua`). Misses are cached too, so repeated lookups for unsupported
-- filetypes stay cheap.
--
-- A provider is a plain table with:
--
--   default_symbol_keywords    list of keywords shown by default (the allowlist for parse_symbol)
--   default_highlight_keywords list of keywords that get highlighted
--   parse_symbol(trimmed, line_nr, all_lines)
--                              -> { keyword, capture_type, display, icon? } or nil;
--                                 capture_type is "function", "method", "class" or "variable"
--   is_comment_line(trimmed)   -> truthy when the line is a comment
--   render_comment(line, line_nr, all_lines)
--                              -> { kind = "marker" | "comment" | "commented_symbol", ... } or nil
--   get_queries() / get_query()  optional Tree-sitter queries, richest first
--
-- To add a language: create the provider file, add its filetype to `DEFAULT_FILETYPES` in
-- `xmap.config`, add a sample file and a case in `scripts/qa_smoke_languages.lua`, and map any
-- new keywords to a group in `xmap.symbol_filter` if the filter should control them.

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
