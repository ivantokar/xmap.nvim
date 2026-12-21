-- Groovy provider, mainly for Gradle build scripts (`build.gradle`, `settings.gradle`, which
-- Neovim detects as `groovy`), and for plain `.groovy` sources.
--
-- It reports classes, interfaces, enums and traits, methods and script functions (`def name(`
-- or `Type name(`), Gradle tasks (`task name {`, `tasks.register('name')`) and top-level blocks
-- such as `dependencies {`. Matching is line based and needs no Groovy Tree-sitter parser, which
-- Neovim does not ship, so there are no scope queries.

local jvm = require("xmap.lang.jvm")
local java = require("xmap.lang.java")

local M = {}

M.default_symbol_keywords = {
	"function",
	"method",
	"class",
	"interface",
	"enum",
	"trait",
	"task",
	"block",
	"return",
}

M.default_highlight_keywords = vim.deepcopy(M.default_symbol_keywords)

local MODIFIERS = {}
for _, word in ipairs({
	"public", "private", "protected", "static", "final", "abstract", "synchronized", "native",
	"strictfp", "transient", "volatile", "def",
}) do
	MODIFIERS[word] = true
end

-- `def` is stripped as a modifier so `def build() {` reaches the method matcher as `build() {`,
-- which it reads as a constructor-shaped line only when capitalized. Lowercase untyped methods
-- are therefore matched here explicitly.
local function untyped_method(cleaned, had_def)
	if not had_def then
		return nil
	end
	local name = cleaned:match("^([%a_$][%w_$]*)%s*%(")
	if name and not cleaned:match("^[%a_$][%w_$]*%s*%b()%s*[^{%s]") then
		return name
	end
	return nil
end

local function classify(trimmed)
	local cleaned = jvm.strip_modifiers(trimmed, MODIFIERS)
	if cleaned:match("^class%s") or cleaned:match("^interface%s") or cleaned:match("^enum%s") or cleaned:match("^trait%s") then
		return "type"
	end
	return nil
end

function M.parse_symbol(line_text, line_nr, all_lines)
	local cleaned, seen = jvm.strip_modifiers(line_text or "", MODIFIERS)
	if cleaned == "" then
		return nil
	end

	local ret = jvm.return_symbol(cleaned)
	if ret then
		return ret
	end

	for _, keyword in ipairs({ "class", "interface", "enum", "trait" }) do
		local name = cleaned:match("^" .. keyword .. "%s+([%a_$][%w_$]*)")
		if name then
			return { keyword = keyword, capture_type = "class", display = keyword .. " " .. name }
		end
	end

	local task = jvm.gradle_task(cleaned)
	if task then
		return { keyword = "task", capture_type = "function", display = "task " .. task }
	end

	local block = jvm.gradle_block(cleaned, all_lines and line_nr and all_lines[line_nr])
	if block then
		return { keyword = "block", capture_type = "class", display = block .. " {}" }
	end

	-- Gradle DSL lines such as `implementation project(':app')` have the same `word word(` shape
	-- as a typed method, so a typed method is only accepted when a body opens after the
	-- parameter list or the parameter list continues on the next line.
	local typed = java.match_method(cleaned)
	if typed and not (cleaned:match("%).-{") or not cleaned:find(")", 1, true)) then
		typed = nil
	end
	local name = typed or untyped_method(cleaned, seen.def)
	if name then
		local member = jvm.enclosing(all_lines, line_nr, classify) == "type"
		return {
			keyword = member and "method" or "function",
			capture_type = member and "method" or "function",
			display = name .. "()",
		}
	end

	return nil
end

M.is_comment_line = jvm.is_comment_line
M.extract_comment = jvm.extract_comment
M.render_comment = jvm.render_comment

return M
