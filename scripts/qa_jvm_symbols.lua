-- Guard the Java, Kotlin and Groovy (Gradle) providers against their sample files.
--
-- Each case runs every line of a sample through the provider the way the minimap does and
-- compares the resulting "keyword: display" list. Listing the whole outline catches false
-- positives (calls, control flow, Gradle DSL lines) as well as missed declarations.

local function assert_true(cond, message)
	if not cond then
		error(message)
	end
end

local function outline(path, filetype)
	local provider = require("xmap.lang").get(filetype)
	assert_true(provider, "no provider for " .. filetype)
	local lines = vim.fn.readfile(path)
	local out = {}
	for i, raw in ipairs(lines) do
		local trimmed = vim.trim(raw)
		if trimmed ~= "" and not (provider.is_comment_line and provider.is_comment_line(trimmed)) then
			local symbol = provider.parse_symbol(trimmed, i, lines)
			if symbol then
				out[#out + 1] = symbol.keyword .. ": " .. symbol.display
			end
		end
	end
	return out
end

local cases = {
	{
		path = "test.java",
		filetype = "java",
		expected = {
			"interface: interface Shape",
			"method: area()",
			"record: record Circle",
			"method: area()",
			"return: return Math.PI * r * r",
			"interface: interface Visitor",
			"method: visit()",
			"enum: enum Color",
			"method: Color()",
			"class: class Service",
			"method: Service()",
			"method: transform()",
			"return: return null",
			"return: return new java.util.HashMap<>()",
			"method: handle()",
			"method: main()",
			"method: run()",
			"class: class Inner",
			"method: count()",
			"interface: @interface Marker",
			"method: value()",
		},
	},
	{
		path = "test.kt",
		filetype = "kotlin",
		expected = {
			"typealias: typealias Handler",
			"interface: interface Shape",
			"method: fun area",
			"interface: interface Visitor",
			"method: fun visit",
			"enum: enum Color",
			"method: fun describe",
			"class: class Result",
			"class: class Ok",
			"object: object Failure",
			"class: class Service",
			"object: companion object Factory",
			"method: fun create",
			"method: fun area",
			"function: fun helper",
			"return: return x * 2",
			"method: fun run",
			"return: return helper(2).toDouble()",
			"method: fun second",
			"function: fun nested",
			"return: return this[index]",
			"method: fun back ticked",
			"object: object Registry",
			"method: fun register",
			"function: fun main",
		},
	},
	{
		path = "build.gradle.kts",
		filetype = "kotlin",
		expected = {
			"block: plugins {}",
			"block: repositories {}",
			"block: dependencies {}",
			"task: task hello",
			"task: task stage",
			"task: task bundle",
		},
	},
	{
		path = "build.gradle",
		filetype = "groovy",
		expected = {
			"block: plugins {}",
			"block: repositories {}",
			"block: dependencies {}",
			"task: task hello",
			"task: task legacy",
			"task: task stage",
			"function: version()",
			"return: return '1.0'",
			"class: class Release",
			"method: bump()",
			"return: return level + 1",
			"method: describe()",
			"trait: trait Named",
			"method: name()",
		},
	},
}

-- Every sample carries TODO, FIXME and MARK comments, and each must come out as a marker.
local function markers(path, filetype)
	local provider = require("xmap.lang").get(filetype)
	local found = {}
	for _, raw in ipairs(vim.fn.readfile(path)) do
		local trimmed = vim.trim(raw)
		if provider.is_comment_line(trimmed) then
			local entry = provider.render_comment(raw)
			if entry and entry.kind == "marker" then
				found[entry.marker] = true
			end
		end
	end
	return found
end

for _, case in ipairs(cases) do
	local found = markers(case.path, case.filetype)
	for _, name in ipairs({ "TODO", "FIXME", "MARK" }) do
		assert_true(found[name], case.path .. " should render a " .. name .. " marker")
	end
end

for _, case in ipairs(cases) do
	local got = outline(case.path, case.filetype)
	local ok = #got == #case.expected
	for i, want in ipairs(case.expected) do
		if got[i] ~= want then
			ok = false
		end
	end
	if not ok then
		error(
			string.format(
				"%s outline mismatch\n--- expected\n%s\n--- got\n%s",
				case.path,
				table.concat(case.expected, "\n"),
				table.concat(got, "\n")
			)
		)
	end
end

print("OK: JVM provider outlines match")
vim.cmd("qa!")
