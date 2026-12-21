// Sample Kotlin file for xmap.nvim: a small chess engine (board, move generation, game loop).
// Open it with `make test-kotlin` to see how the minimap renders each construct.
//
// NOTE: Castling and en passant are left out on purpose to keep the sample readable.
package chess

import kotlin.math.abs

// MARK: - Model

// A callback invoked after every move, for example to redraw a board.
typealias MoveListener = (Move) -> Unit

// The two sides. Each side knows its opponent and which way its pawns move.
enum class Color(val pawnDirection: Int) {
    WHITE(1),
    BLACK(-1);

    fun opposite(): Color = if (this == WHITE) BLACK else WHITE
}

// The letter is what appears in algebraic notation; pawns have none.
enum class PieceKind(val letter: Char, val value: Int) {
    PAWN(' ', 1),
    KNIGHT('N', 3),
    BISHOP('B', 3),
    ROOK('R', 5),
    QUEEN('Q', 9),
    KING('K', 0),
}

// Data classes, like any class with modifiers, are listed as classes.
data class Piece(val color: Color, val kind: PieceKind) {
    val isSlider: Boolean
        get() = kind == PieceKind.BISHOP || kind == PieceKind.ROOK || kind == PieceKind.QUEEN
}

data class Square(val file: Int, val rank: Int) {
    val isOnBoard: Boolean
        get() = file in 0..7 && rank in 0..7

    fun offset(fileDelta: Int, rankDelta: Int) = Square(file + fileDelta, rank + rankDelta)

    override fun toString(): String = "${'a' + file}${rank + 1}"
}

data class Move(val from: Square, val to: Square, val promotes: Boolean = false) {
    override fun toString(): String = "$from-$to" + if (promotes) "=Q" else ""
}

// A single-method interface can be implemented with a lambda.
fun interface Player {
    fun chooseMove(board: Board, side: Color, legalMoves: List<Move>): Move
}

// The outcome of asking the game to play a move.
sealed interface MoveResult {
    data class Played(val move: Move) : MoveResult
    data class Rejected(val reason: String) : MoveResult
}

// MARK: - Board

class Board private constructor(private val squares: Array<Array<Piece?>>) {
    constructor() : this(Array(8) { arrayOfNulls<Piece>(8) }) {
        setUp()
    }

    // Copies are cheap and let the game test a move without touching the real position.
    fun copy(): Board = Board(Array(8) { file -> squares[file].copyOf() })

    operator fun get(square: Square): Piece? = squares[square.file][square.rank]

    private operator fun set(square: Square, piece: Piece?) {
        squares[square.file][square.rank] = piece
    }

    private fun setUp() {
        val backRank = listOf(
            PieceKind.ROOK, PieceKind.KNIGHT, PieceKind.BISHOP, PieceKind.QUEEN,
            PieceKind.KING, PieceKind.BISHOP, PieceKind.KNIGHT, PieceKind.ROOK,
        )
        for (file in 0..7) {
            this[Square(file, 0)] = Piece(Color.WHITE, backRank[file])
            this[Square(file, 1)] = Piece(Color.WHITE, PieceKind.PAWN)
            this[Square(file, 6)] = Piece(Color.BLACK, PieceKind.PAWN)
            this[Square(file, 7)] = Piece(Color.BLACK, backRank[file])
        }
    }

    // A pawn reaching the last rank is promoted to a queen automatically.
    fun apply(move: Move) {
        val moving = checkNotNull(this[move.from]) { "No piece on ${move.from}" }
        this[move.to] = if (move.promotes) moving.copy(kind = PieceKind.QUEEN) else moving
        this[move.from] = null
    }

    fun findKing(side: Color): Square? {
        for (file in 0..7) {
            for (rank in 0..7) {
                val piece = squares[file][rank]
                if (piece?.color == side && piece.kind == PieceKind.KING) {
                    return Square(file, rank)
                }
            }
        }
        return null
    }

    // The companion holds the one directional table every generator shares.
    companion object Directions {
        val DIAGONALS = listOf(1 to 1, 1 to -1, -1 to 1, -1 to -1)
        val STRAIGHTS = listOf(1 to 0, -1 to 0, 0 to 1, 0 to -1)
        val KNIGHT_JUMPS = listOf(1 to 2, 2 to 1, -1 to 2, -2 to 1, 1 to -2, 2 to -1, -1 to -2, -2 to -1)

        fun distance(a: Square, b: Square): Int = maxOf(abs(a.file - b.file), abs(a.rank - b.rank))
    }
}

// MARK: - Move generation

// Pseudo-legal moves ignore whether the mover's own king ends up in check; the game filters those.
object MoveGenerator {
    fun generate(board: Board, side: Color): List<Move> {
        val moves = mutableListOf<Move>()
        for (file in 0..7) {
            for (rank in 0..7) {
                val from = Square(file, rank)
                val piece = board[from] ?: continue
                if (piece.color == side) {
                    addMovesFor(board, from, piece, moves)
                }
            }
        }
        return moves
    }

    private fun addMovesFor(board: Board, from: Square, piece: Piece, out: MutableList<Move>) {
        when (piece.kind) {
            PieceKind.PAWN -> addPawnMoves(board, from, piece, out)
            PieceKind.KNIGHT -> addSteps(board, from, piece, Board.KNIGHT_JUMPS, out)
            PieceKind.BISHOP -> addRays(board, from, piece, Board.DIAGONALS, out)
            PieceKind.ROOK -> addRays(board, from, piece, Board.STRAIGHTS, out)
            PieceKind.QUEEN -> {
                addRays(board, from, piece, Board.DIAGONALS, out)
                addRays(board, from, piece, Board.STRAIGHTS, out)
            }
            PieceKind.KING -> {
                addSteps(board, from, piece, Board.DIAGONALS, out)
                addSteps(board, from, piece, Board.STRAIGHTS, out)
            }
        }
    }

    // Parameter lists that span several lines are recognized on the first one.
    private fun addRays(
        board: Board,
        from: Square,
        piece: Piece,
        directions: List<Pair<Int, Int>>,
        out: MutableList<Move>,
    ) {
        for ((df, dr) in directions) {
            var target = from.offset(df, dr)
            while (target.isOnBoard) {
                val occupant = board[target]
                if (occupant == null) {
                    out += Move(from, target)
                } else {
                    if (occupant.color != piece.color) out += Move(from, target)
                    break
                }
                target = target.offset(df, dr)
            }
        }
    }

    private fun addSteps(
        board: Board,
        from: Square,
        piece: Piece,
        steps: List<Pair<Int, Int>>,
        out: MutableList<Move>,
    ) {
        for ((df, dr) in steps) {
            val target = from.offset(df, dr)
            if (target.isOnBoard && board[target]?.color != piece.color) {
                out += Move(from, target)
            }
        }
    }

    private fun addPawnMoves(board: Board, from: Square, piece: Piece, out: MutableList<Move>) {
        val direction = piece.color.pawnDirection
        val lastRank = if (piece.color == Color.WHITE) 7 else 0
        val startRank = if (piece.color == Color.WHITE) 1 else 6

        // A local function keeps the promotion rule in one place.
        fun moveTo(target: Square) = Move(from, target, promotes = target.rank == lastRank)

        val ahead = from.offset(0, direction)
        if (ahead.isOnBoard && board[ahead] == null) {
            out += moveTo(ahead)
            val twoAhead = from.offset(0, 2 * direction)
            if (from.rank == startRank && board[twoAhead] == null) out += moveTo(twoAhead)
        }
        for (fileDelta in listOf(-1, 1)) {
            val capture = from.offset(fileDelta, direction)
            val victim = if (capture.isOnBoard) board[capture] else null
            if (victim != null && victim.color != piece.color) out += moveTo(capture)
        }
    }
}

// MARK: - Game

class Game(private val listener: MoveListener? = null) {
    private val board = Board()
    private val history = mutableListOf<Move>()

    var turn: Color = Color.WHITE
        private set

    // The king is attacked when any opposing pseudo-legal move lands on its square.
    fun isInCheck(position: Board, side: Color): Boolean {
        val king = position.findKing(side) ?: return false
        return MoveGenerator.generate(position, side.opposite()).any { it.to == king }
    }

    fun legalMoves(): List<Move> = MoveGenerator.generate(board, turn).filter { candidate ->
        // FIXME: copying the whole board for every candidate is slow for deep searches
        val trial = board.copy().also { it.apply(candidate) }
        !isInCheck(trial, turn)
    }

    fun isCheckmate(): Boolean = legalMoves().isEmpty() && isInCheck(board, turn)

    fun isStalemate(): Boolean = legalMoves().isEmpty() && !isInCheck(board, turn)

    fun play(move: Move): MoveResult {
        if (move !in legalMoves()) {
            return MoveResult.Rejected("Illegal move: $move")
        }
        board.apply(move)
        history += move
        turn = turn.opposite()
        listener?.invoke(move)
        return MoveResult.Played(move)
    }

    // Material balance from the point of view of one side; the helper is a method on Board.
    fun Board.material(side: Color): Int {
        var total = 0
        for (file in 0..7) {
            for (rank in 0..7) {
                val piece = this[Square(file, rank)] ?: continue
                total += if (piece.color == side) piece.kind.value else -piece.kind.value
            }
        }
        return total
    }

    fun balance(side: Color): Int = board.material(side)
}

// Extension functions on other types are listed like any function.
fun List<Move>.describe(): String = joinToString(", ") { it.toString() }

// A player built from a lambda thanks to the `fun interface` above.
val firstMovePlayer = Player { _, _, legalMoves -> legalMoves.first() }

fun main() {
    // The anonymous object shows that members of object expressions count as methods.
    val printer = object : Runnable {
        override fun run() = println("Starting a new game")
    }
    printer.run()

    val game = Game { move -> println("played $move") }
    // TODO: read moves from standard input instead of playing the first legal move
    repeat(10) {
        if (!game.isCheckmate()) {
            game.play(firstMovePlayer.chooseMove(Board(), game.turn, game.legalMoves()))
        }
    }
}
