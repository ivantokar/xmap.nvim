-- Kotlin provider: classes (including data, sealed, enum and annotation classes), interfaces,
-- objects, type aliases, functions and methods, plus `//` and `/* */` comments.
--
-- It also serves Gradle Kotlin DSL scripts (`build.gradle.kts`, `settings.gradle.kts`, which
-- Neovim detects as `kotlin`): task declarations and top-level blocks such as `plugins {` show
-- up as `task` and `block` entries.
--
-- Rendering uses line heuristics only, so it works without a Kotlin Tree-sitter parser. A
-- function is a method when the nearest less-indented declaration is a class, interface or
-- object, and a plain function otherwise (top level or nested in another function). Properties
-- are not reported: locals and members look the same on one line and would add mostly noise.

local jvm = require("xmap.lang.jvm")

local M = {}

M.default_symbol_keywords = {
	"function",
	"method",
	"class",
	"interface",
	"object",
	"enum",
	"typealias",
	"task",
	"block",
	"return",
}

M.default_highlight_keywords = vim.deepcopy(M.default_symbol_keywords)

-- Ordered richest -> most compatible. The `fwcd` grammar models interfaces and enums as
-- `class_declaration`, so the fallback leans on that.
local QUERY_VARIANTS = {
	[[
    (class_declaration) @class
    (object_declaration) @class
    (type_alias) @class
    (function_declaration) @function
  ]],
	[[
    (class_declaration) @class
    (object_declaration) @class
    (function_declaration) @function
  ]],
}

function M.get_queries()
	return QUERY_VARIANTS
end

function M.get_query()
	return QUERY_VARIANTS[1]
end

-- `enum` and `companion` are deliberately absent: they change what the declaration is, so
-- they are inspected instead of discarded.
local MODIFIERS = {}
for _, word in ipairs({
	"public", "private", "protected", "internal", "open", "final", "abstract", "sealed", "data",
	"inner", "annotation", "value", "inline", "noinline", "crossinline", "suspend", "tailrec",
	"operator", "infix", "external", "override", "lateinit", "const", "expect", "actual",
	"reified", "vararg", "fun",
}) do
	MODIFIERS[word] = true
end

-- Strips modifiers except that `fun` only counts as a modifier in `fun interface`; elsewhere it
-- introduces a function. Returns the remainder and whether `enum` or `companion` was seen.
local function strip(text)
	local out = jvm.strip_annotations(text)
	local is_enum, is_companion = false, false
	while true do
		local word, rest = out:match("^([%a]+)%s+(.*)$")
		if not word then
			break
		end
		if word == "fun" and not rest:match("^interface%f[%W]") then
			break
		elseif word == "enum" and rest:match("^class%f[%W]") then
			is_enum = true
			out = rest
		elseif word == "companion" and rest:match("^object%f[%W]") then
			is_companion = true
			out = rest
		elseif MODIFIERS[word] then
			out = jvm.strip_annotations(rest)
		else
			break
		end
	end
	return out, is_enum, is_companion
end

local function type_header(cleaned)
	return cleaned:match("^class%s+[%a_`]")
		or cleaned:match("^interface%s+[%a_`]")
		or cleaned:match("^object%f[%W]")
end

local function classify(trimmed)
	local cleaned = strip(trimmed)
	if type_header(cleaned) then
		return "type"
	end
	-- An object expression (`val r = object : Runnable {`) owns its members like a class does.
	if trimmed:match("%f[%w]object%s*:[^{]*{%s*$") then
		return "type"
	end
	if cleaned:match("^fun%f[%W]") then
		return "function"
	end
	return nil
end

-- Extracts the function name from the text after `fun`: it may start with type parameters and
-- a receiver (`<T> List<T>.second()`) and may be a backticked name.
local function function_name(rest)
	local head = rest:match("^(.-)%(")
	if not head then
		return nil
	end
	local quoted = head:match("`([^`]+)`%s*$")
	if quoted then
		return quoted
	end
	head = head:gsub("%b<>", "")
	return head:match("([%a_][%w_]*)%s*$")
end

function M.parse_symbol(line_text, line_nr, all_lines)
	local cleaned, is_enum, is_companion = strip(line_text or "")
	if cleaned == "" then
		return nil
	end

	local ret = jvm.return_symbol(cleaned)
	if ret then
		return ret
	end

	local fun_rest = cleaned:match("^fun%s+(.*)$")
	if fun_rest then
		local name = function_name(fun_rest)
		if name then
			local member = jvm.enclosing(all_lines, line_nr, classify) == "type"
			return {
				keyword = member and "method" or "function",
				capture_type = member and "method" or "function",
				display = "fun " .. name,
			}
		end
		return nil
	end

	local enum_name = is_enum and cleaned:match("^class%s+([%a_][%w_]*)")
	if enum_name then
		return { keyword = "enum", capture_type = "class", display = "enum " .. enum_name }
	end

	for _, keyword in ipairs({ "class", "interface" }) do
		local name = cleaned:match("^" .. keyword .. "%s+([%a_][%w_]*)")
		if name then
			return { keyword = keyword, capture_type = "class", display = keyword .. " " .. name }
		end
	end

	if cleaned:match("^object%f[%W]") then
		local name = cleaned:match("^object%s+([%a_][%w_]*)")
		if name or is_companion then
			local label = (is_companion and "companion " or "") .. "object" .. (name and (" " .. name) or "")
			return { keyword = "object", capture_type = "class", display = label }
		end
		return nil
	end

	local alias = cleaned:match("^typealias%s+([%a_][%w_]*)")
	if alias then
		return { keyword = "typealias", capture_type = "class", display = "typealias " .. alias }
	end

	local task = jvm.gradle_task(cleaned)
	if task then
		return { keyword = "task", capture_type = "function", display = "task " .. task }
	end

	local block = jvm.gradle_block(cleaned, all_lines and line_nr and all_lines[line_nr])
	if block then
		return { keyword = "block", capture_type = "class", display = block .. " {}" }
	end

	return nil
end

M.is_comment_line = jvm.is_comment_line
M.extract_comment = jvm.extract_comment
M.render_comment = jvm.render_comment

return M
