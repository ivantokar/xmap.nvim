-- PURPOSE:
-- - Rust language provider: turns source lines into minimap symbol and comment entries.
-- CONSTRAINTS:
-- - Line-based heuristics only (no Tree-sitter needed to render); Tree-sitter queries below
--   are used for scope highlighting when a parser is installed.
-- - Comment handling is shared with the C provider (`//`, `///`, `//!`, `/* */`).

local c = require("xmap.lang.c")

local M = {}

M.default_symbol_keywords = {
	"fn",
	"method",
	"struct",
	"enum",
	"union",
	"trait",
	"impl",
	"mod",
	"type",
	"macro",
	"const",
	"static",
	"return",
}

M.default_highlight_keywords = vim.deepcopy(M.default_symbol_keywords)

-- Ordered richest -> most compatible so older `tree-sitter-rust` grammars still load one.
local QUERY_VARIANTS = {
	[[
    (function_item) @function
    (struct_item) @class
    (enum_item) @class
    (union_item) @class
    (trait_item) @class
    (impl_item) @class
    (mod_item) @class
    (type_item) @class
    (macro_definition) @function
    (const_item) @variable
    (static_item) @variable
  ]],
	[[
    (function_item) @function
    (struct_item) @class
    (enum_item) @class
    (trait_item) @class
    (impl_item) @class
    (mod_item) @class
  ]],
}

function M.get_queries()
	return QUERY_VARIANTS
end

function M.get_query()
	return QUERY_VARIANTS[1]
end

-- Qualifiers that may precede an item keyword: `pub(crate) async unsafe extern "C" fn ...`.
local QUALIFIERS = { "pub", "default", "async", "unsafe", "safe", "extern", "const" }

local function strip_qualifiers(text)
	-- PURPOSE:
	-- - Drop visibility and qualifier prefixes so item keywords are at the start of the line.
	-- NOTE:
	-- - `const` is only a qualifier when followed by another item keyword (`const fn`, `const unsafe fn`).
	local out = vim.trim(text)
	out = out:gsub("^pub%s*%b()%s*", "pub ")
	local changed = true
	while changed do
		changed = false
		for _, word in ipairs(QUALIFIERS) do
			local rest = out:match("^" .. word .. "%s+(.*)$")
			if rest then
				if word == "const" and not (rest:match("^fn%f[%W]") or rest:match("^unsafe%f[%W]") or rest:match("^async%f[%W]") or rest:match("^extern%f[%W]")) then
					break
				end
				if word == "extern" then
					-- Skip an optional ABI string: extern "C" fn
					rest = rest:gsub('^"[^"]*"%s*', "")
				end
				out = rest
				changed = true
				break
			end
		end
	end
	return out
end

local function indent_of(line)
	return #(line:match("^%s*") or "")
end

local ITEM_KEYWORDS = { "fn", "mod", "struct", "enum", "union", "type", "macro_rules" }

local function is_method(line_nr, all_lines)
	-- PURPOSE:
	-- - Tell a method (`fn` inside `impl`/`trait`) from a free function using indentation only.
	-- ALGORITHM:
	-- - Walk upward over lines with smaller indentation; the nearest one that starts an item decides.
	--   `impl`/`trait` -> method; any other item (`fn`, `mod`, ...) -> not a method.
	-- - Lines that are not item headers (`{`, `where`, `T: Bound,`, `}`) are skipped, which keeps
	--   multi-line `impl ... where ... {` headers working.
	if not (line_nr and all_lines and all_lines[line_nr]) then
		return false
	end
	local indent = indent_of(all_lines[line_nr])
	if indent == 0 then
		return false
	end
	for i = line_nr - 1, 1, -1 do
		local candidate = all_lines[i]
		if candidate:match("%S") and indent_of(candidate) < indent then
			local header = strip_qualifiers(candidate)
			if header:match("^impl%f[%W]") or header:match("^trait%f[%W]") then
				return true
			end
			for _, keyword in ipairs(ITEM_KEYWORDS) do
				if header:match("^" .. keyword .. "%f[%W]") then
					return false
				end
			end
		end
	end
	return false
end

local function item_name(rest)
	-- Names may be raw identifiers (`r#type`) and are followed by generics, `(`, `:`, `{`, `;` or `=`.
	return rest:match("^(r#[%a_][%w_]*)") or rest:match("^([%a_][%w_]*)")
end

function M.parse_symbol(line_text, line_nr, all_lines)
	local cleaned = strip_qualifiers(line_text or "")
	if cleaned == "" then
		return nil
	end

	if cleaned == "return" or cleaned:match("^return%f[%W]") then
		local rest = vim.trim((cleaned:gsub("^return", "", 1))):gsub(";+$", "")
		return { keyword = "return", capture_type = "function", display = rest ~= "" and ("return " .. rest) or "return" }
	end

	local fn_rest = cleaned:match("^fn%s+(.*)$")
	if fn_rest then
		local name = item_name(fn_rest)
		if name then
			local method = is_method(line_nr, all_lines)
			return {
				keyword = method and "method" or "fn",
				capture_type = method and "method" or "function",
				display = "fn " .. name,
			}
		end
	end

	for _, keyword in ipairs({ "struct", "enum", "union", "trait", "mod", "type" }) do
		local rest = cleaned:match("^" .. keyword .. "%s+(.*)$")
		if rest then
			local name = item_name(rest)
			if name then
				return { keyword = keyword, capture_type = "class", display = keyword .. " " .. name }
			end
		end
	end

	for _, keyword in ipairs({ "const", "static" }) do
		local rest = cleaned:match("^" .. keyword .. "%s+(.*)$")
		if rest then
			rest = rest:gsub("^mut%s+", "")
			local name = item_name(rest)
			if name then
				return { keyword = keyword, capture_type = "variable", display = keyword .. " " .. name }
			end
		end
	end

	local impl_rest = cleaned:match("^impl%f[%W](.*)$")
	if impl_rest then
		-- `impl<T> Trait for Type {` -> `impl Trait for Type`
		local header = vim.trim(impl_rest:gsub("^%s*%b<>", ""):gsub("%s*where%f[%W].*$", ""):gsub("%s*{.*$", ""))
		if header ~= "" then
			return { keyword = "impl", capture_type = "class", display = "impl " .. header }
		end
	end

	local macro = cleaned:match("^macro_rules!%s*([%a_][%w_]*)")
	if macro then
		return { keyword = "macro", capture_type = "function", display = "macro " .. macro .. "!" }
	end

	return nil
end

M.is_comment_line = c.is_comment_line
M.extract_comment = c.extract_comment
M.render_comment = c.render_comment

return M
