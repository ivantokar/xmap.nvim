-- Java provider: classes, interfaces, enums, records, annotation types, methods and
-- constructors, plus `//` and `/* */` comments.
--
-- Rendering uses line heuristics only, so it works without a Java Tree-sitter parser; the
-- queries below only add scope highlighting when one is installed. A declaration that spans
-- several lines is recognized on its first line. Fields are not reported because they would
-- drown out the structure of data-heavy classes.
--
-- The method matcher is exported (`match_method`) because the Groovy provider uses the same
-- `type name(` shape.

local jvm = require("xmap.lang.jvm")

local M = {}

M.default_symbol_keywords = {
	"class",
	"interface",
	"enum",
	"record",
	"method",
	"return",
}

M.default_highlight_keywords = vim.deepcopy(M.default_symbol_keywords)

local QUERY_VARIANTS = {
	[[
    (class_declaration) @class
    (interface_declaration) @class
    (enum_declaration) @class
    (record_declaration) @class
    (annotation_type_declaration) @class
    (method_declaration) @method
    (constructor_declaration) @method
  ]],
	[[
    (class_declaration) @class
    (interface_declaration) @class
    (enum_declaration) @class
    (method_declaration) @method
  ]],
}

function M.get_queries()
	return QUERY_VARIANTS
end

function M.get_query()
	return QUERY_VARIANTS[1]
end

local MODIFIERS = {}
for _, word in ipairs({
	"public", "private", "protected", "static", "final", "abstract", "synchronized", "native",
	"strictfp", "default", "sealed", "non-sealed", "transient", "volatile",
}) do
	MODIFIERS[word] = true
end

-- Words that can start a statement and so can never be a return type. Without this a line such
-- as `else if (x) {` or `throw new Foo(1);` would look like a method named `if` or `new`.
local STATEMENT_WORDS = {}
for _, word in ipairs({
	"if", "else", "for", "while", "do", "switch", "case", "catch", "try", "finally", "return",
	"throw", "new", "assert", "break", "continue", "yield", "synchronized", "super", "this",
	"import", "package",
}) do
	STATEMENT_WORDS[word] = true
end

-- Matches `ReturnType name(` and `Name(` (constructor) on a line whose modifiers and
-- annotations are already stripped. Returns the method name or nil.
function M.match_method(cleaned)
	local prefix, name = cleaned:match("^([%w_<>%[%]%.,?&@ ]+)%s([%a_$][%w_$]*)%s*%(")
	if prefix and name then
		-- A generic method starts with `<T>`, so there may be no leading word to check.
		local first = prefix:match("^([%w_]+)")
		if not (first and STATEMENT_WORDS[first]) and not STATEMENT_WORDS[name] then
			return name
		end
		return nil
	end

	-- Constructors have no return type. A capitalized name followed by a parameter list that
	-- opens a body, or that continues on the next line, cannot be a call: Java needs `new`.
	local ctor = cleaned:match("^(%u[%w_$]*)%s*%(")
	if ctor and (cleaned:match("{%s*$") or not cleaned:find(")", 1, true)) then
		return ctor
	end

	return nil
end

function M.parse_symbol(line_text)
	local cleaned = jvm.strip_modifiers(line_text or "", MODIFIERS)
	if cleaned == "" then
		return nil
	end

	local ret = jvm.return_symbol(cleaned)
	if ret then
		return ret
	end

	local annotation = cleaned:match("^@interface%s+([%a_$][%w_$]*)")
	if annotation then
		return { keyword = "interface", capture_type = "class", display = "@interface " .. annotation }
	end

	for _, keyword in ipairs({ "class", "interface", "enum", "record" }) do
		local name = cleaned:match("^" .. keyword .. "%s+([%a_$][%w_$]*)")
		if name then
			return { keyword = keyword, capture_type = "class", display = keyword .. " " .. name }
		end
	end

	local method = M.match_method(cleaned)
	if method then
		return { keyword = "method", capture_type = "method", display = method .. "()" }
	end

	return nil
end

M.is_comment_line = jvm.is_comment_line
M.extract_comment = jvm.extract_comment
M.render_comment = jvm.render_comment

return M
