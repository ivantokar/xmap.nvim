-- Helpers shared by the Java, Kotlin and Groovy providers (this is not a provider itself).
--
-- It owns the pieces those languages have in common: C-style comments, stripping annotations
-- and modifiers, telling members from top-level functions, and recognizing Gradle build-script
-- constructs (tasks and top-level blocks). Everything here is line based so it keeps working
-- without a Tree-sitter parser.

local c = require("xmap.lang.c")

local M = {}

M.is_comment_line = c.is_comment_line

-- The C comment parser knows TODO, FIXME, NOTE, WARNING, BUG and HACK. `// MARK: - Section` is
-- common in Kotlin and Java code that also targets Apple platforms, so it is recognized here the
-- same way the Swift provider does it.
function M.extract_comment(line)
	local text, marker, flag, raw_text = c.extract_comment(line)
	if text and not marker and text:match("^MARK:") then
		text = text:gsub("^MARK:%s*%-?%s*", "")
		return text, "MARK", flag, raw_text
	end
	return text, marker, flag, raw_text
end

function M.render_comment(line)
	local text, marker = M.extract_comment(line)
	if marker then
		return { kind = "marker", marker = marker, text = text or "" }
	end
	if text then
		return { kind = "comment", marker = nil, text = text }
	end
	return nil
end

local function ltrim(text)
	return (text:gsub("^%s+", ""))
end

-- Removes leading annotations such as `@Override`, `@Foo(a = 1)` or `@file:JvmName("X")`. An
-- annotation whose argument list continues on the next line is dropped up to its `(`, which
-- leaves nothing declaration-like behind.
function M.strip_annotations(text)
	local out = ltrim(text)
	while out:sub(1, 1) == "@" and not out:match("^@interface%f[%W]") do
		local rest = out:match("^@[%w_.:]+(.*)$")
		if not rest then
			return ""
		end
		rest = ltrim(rest)
		if rest:sub(1, 1) == "(" then
			local group = rest:match("^%b()")
			if not group then
				return ""
			end
			rest = ltrim(rest:sub(#group + 1))
		end
		out = rest
	end
	return out
end

-- Removes leading modifier words found in `modifiers` (a set) and returns the remainder plus
-- the set of modifiers that were removed.
function M.strip_modifiers(text, modifiers)
	local out = M.strip_annotations(text)
	local seen = {}
	while true do
		local word, rest = out:match("^([%a-]+)%s+(.*)$")
		if word and modifiers[word] then
			seen[word] = true
			out = M.strip_annotations(rest)
		else
			break
		end
	end
	return out, seen
end

function M.return_symbol(cleaned)
	if cleaned == "return" or cleaned:match("^return[%s@;(]") then
		local rest = vim.trim((cleaned:gsub("^return@?[%w_]*", "", 1))):gsub(";+$", "")
		return { keyword = "return", capture_type = "function", display = rest ~= "" and ("return " .. rest) or "return" }
	end
	return nil
end

local function indent_of(line)
	return #(line:match("^%s*") or "")
end

-- Weak so a cached analysis disappears together with the line table of the render it belongs
-- to; the minimap builds a fresh line table for every render.
local enclosing_cache = setmetatable({}, { __mode = "k" })

-- Returns what encloses a line, found from indentation alone: the classification ("type",
-- "function", ...) of the nearest less-indented header line, or nil at the top level.
--
-- `classify(trimmed)` returns a string for header lines and nil for everything else. One
-- forward pass fills a table for the whole buffer, so asking for every line stays linear even
-- in files with thousands of members. Lines that start with a closing bracket are skipped
-- because a `) {` that ends a multi-line signature sits at the header's own indentation and
-- must not end the header's scope.
function M.enclosing(all_lines, line_nr, classify)
	if not (all_lines and line_nr) then
		return nil
	end
	local cached = enclosing_cache[all_lines]
	if not cached or cached.classify ~= classify then
		local kinds = {}
		local stack = {}
		for i, raw in ipairs(all_lines) do
			local trimmed = vim.trim(raw)
			local first = trimmed:sub(1, 1)
			if trimmed ~= "" and first ~= ")" and first ~= "}" and first ~= "]" then
				local indent = indent_of(raw)
				while #stack > 0 and stack[#stack].indent >= indent do
					stack[#stack] = nil
				end
				kinds[i] = stack[#stack] and stack[#stack].kind or false
				local kind = classify(trimmed)
				if kind then
					stack[#stack + 1] = { indent = indent, kind = kind }
				end
			end
		end
		cached = { classify = classify, kinds = kinds }
		enclosing_cache[all_lines] = cached
	end
	return cached.kinds[line_nr] or nil
end

local TASK_FACTORIES = { register = true, create = true, named = true, registering = true, creating = true }

-- Recognizes Gradle task declarations in both DSLs:
--   tasks.register("name"), tasks.register<Type>("name"), tasks.named('name')
--   val name by tasks.registering / creating           (Kotlin DSL)
--   task name { ... }, task('name')                    (Groovy DSL)
-- Returns the task name or nil.
function M.gradle_task(cleaned)
	local factory, rest = cleaned:match("^tasks%.(%a+)(.*)$")
	if factory and TASK_FACTORIES[factory] then
		rest = rest:gsub("^%s*%b<>", "")
		local name = rest:match("^%s*%(%s*[\"']([^\"']+)[\"']")
		if name then
			return name
		end
	end

	local var, kind = cleaned:match("^va[lr]%s+([%a_][%w_]*)%s+by%s+tasks%.(%a+)")
	if var and TASK_FACTORIES[kind] then
		return var
	end

	return cleaned:match("^task%s*%(%s*[\"']([^\"']+)[\"']") or cleaned:match("^task%s+([%a_][%w_]*)")
end

-- Top-level `name {` lines such as `plugins {`, `dependencies {` or `android {`. Only column
-- zero counts: at that depth the shape cannot be anything but a build-script block in Kotlin
-- scripts and Groovy, and deeper blocks are mostly lambdas that would only add noise.
function M.gradle_block(trimmed, raw)
	-- Without the raw line (commented-out code) the column is unknown, so nothing matches.
	if not raw or raw:match("^%s") then
		return nil
	end
	local name = trimmed:match("^([%a_][%w_]*)%s*{%s*$")
	if name and name ~= "else" and name ~= "try" and name ~= "finally" and name ~= "do" then
		return name
	end
	return nil
end

return M
