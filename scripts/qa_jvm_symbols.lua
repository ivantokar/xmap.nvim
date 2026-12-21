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
			"enum: enum Color",
			"method: Color()",
			"method: pawnDirection()",
			"return: return pawnDirection",
			"method: opposite()",
			"return: return this == WHITE ? BLACK : WHITE",
			"enum: enum PieceKind",
			"method: PieceKind()",
			"method: letter()",
			"return: return letter",
			"record: record Piece",
			"method: isSlider()",
			"return: return kind == PieceKind.BISHOP || kind == PieceKind.ROOK || kind == PieceKind.QUEEN",
			"record: record Square",
			"method: isOnBoard()",
			"return: return file >= 0 && file < 8 && rank >= 0 && rank < 8",
			"method: offset()",
			"return: return new Square(file + fileDelta, rank + rankDelta)",
			"method: toString()",
			"return: return \"\" + (char) ('a' + file) + (rank + 1)",
			"record: record Move",
			"method: toString()",
			'return: return from + "-" + to + (promotes ? "=Q" : "")',
			"interface: interface Player",
			"method: chooseMove()",
			"interface: @interface Experimental",
			"method: reason()",
			"class: class Board",
			"method: Board()",
			"method: copy()",
			"return: return clone",
			"method: pieceAt()",
			"return: return Optional.ofNullable(squares[square.file()][square.rank()])",
			"method: place()",
			"method: setUp()",
			"method: apply()",
			"method: findKing()",
			"return: return Optional.of(new Square(file, rank))",
			"return: return Optional.empty()",
			"class: class MoveGenerator",
			"method: order()",
			"method: generate()",
			"return: return order(moves)",
			"method: addMovesFor()",
			"method: addRays()",
			"method: addSteps()",
			"method: addPawnMoves()",
			"class: class Game",
			"method: Game()",
			"method: order()",
			"return: return moves",
			"method: turn()",
			"return: return turn",
			"method: isInCheck()",
			"return: return false",
			"return: return true",
			"return: return false",
			"method: legalMoves()",
			"return: return legal",
			"method: isCheckmate()",
			"return: return legalMoves().isEmpty() && isInCheck(board, turn)",
			"method: isStalemate()",
			"return: return legalMoves().isEmpty() && !isInCheck(board, turn)",
			"method: play()",
			"class: class Scorer",
			"method: score()",
			"return: return total",
			"method: main()",
		},
	},
	{
		path = "test.kt",
		filetype = "kotlin",
		expected = {
			"typealias: typealias MoveListener",
			"enum: enum Color",
			"method: fun opposite",
			"enum: enum PieceKind",
			"class: class Piece",
			"class: class Square",
			"method: fun offset",
			"method: fun toString",
			"class: class Move",
			"method: fun toString",
			"interface: interface Player",
			"method: fun chooseMove",
			"interface: interface MoveResult",
			"class: class Played",
			"class: class Rejected",
			"class: class Board",
			"method: fun copy",
			"method: fun get",
			"method: fun set",
			"method: fun setUp",
			"method: fun apply",
			"method: fun findKing",
			"return: return Square(file, rank)",
			"return: return null",
			"object: companion object Directions",
			"method: fun distance",
			"object: object MoveGenerator",
			"method: fun generate",
			"return: return moves",
			"method: fun addMovesFor",
			"method: fun addRays",
			"method: fun addSteps",
			"method: fun addPawnMoves",
			"function: fun moveTo",
			"class: class Game",
			"method: fun isInCheck",
			"return: return MoveGenerator.generate(position, side.opposite()).any { it.to == king }",
			"method: fun legalMoves",
			"method: fun isCheckmate",
			"method: fun isStalemate",
			"method: fun play",
			'return: return MoveResult.Rejected("Illegal move: $move")',
			"return: return MoveResult.Played(move)",
			"method: fun material",
			"return: return total",
			"method: fun balance",
			"function: fun describe",
			"function: fun main",
			"method: fun run",
		},
	},
	{
		path = "build.gradle.kts",
		filetype = "kotlin",
		expected = {
			"block: plugins {}",
			"block: repositories {}",
			"block: dependencies {}",
			"block: kotlin {}",
			"block: application {}",
			"task: task perft",
			"task: task stageOpenings",
			"task: task bundle",
			"task: task assemble",
		},
	},
	{
		path = "build.gradle",
		filetype = "groovy",
		expected = {
			"block: plugins {}",
			"block: repositories {}",
			"block: dependencies {}",
			"block: java {}",
			"block: application {}",
			"function: isCi()",
			"return: return System.getenv('CI') != null",
			"class: class Perft",
			"method: describe()",
			'return: return "perft depth ${depth}"',
			"method: expected()",
			"trait: trait Named",
			"method: name()",
			"block: test {}",
			"task: task perft",
			"task: task stageOpenings",
			"task: task bundle",
			"task: task assemble",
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
