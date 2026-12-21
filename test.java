// Sample Java file for xmap.nvim: a small chess engine (board, move generation, game loop).
// Open it with `make test-java` to see how the minimap renders each construct.
//
// NOTE: Castling and en passant are left out on purpose to keep the sample readable.
package chess;

import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

// MARK: - Model

// The two sides. Each side knows its opponent and which way its pawns move.
enum Color {
    WHITE(1),
    BLACK(-1);

    private final int pawnDirection;

    // Constants with a body-less constructor are common for small enums.
    Color(int pawnDirection) {
        this.pawnDirection = pawnDirection;
    }

    int pawnDirection() {
        return pawnDirection;
    }

    Color opposite() {
        return this == WHITE ? BLACK : WHITE;
    }
}

// The letter is what appears in algebraic notation; pawns have none.
enum PieceKind {
    PAWN(' '),
    KNIGHT('N'),
    BISHOP('B'),
    ROOK('R'),
    QUEEN('Q'),
    KING('K');

    private final char letter;

    PieceKind(char letter) {
        this.letter = letter;
    }

    char letter() {
        return letter;
    }
}

// Records are listed with the record keyword; their compact bodies still show methods.
record Piece(Color color, PieceKind kind) {
    boolean isSlider() {
        return kind == PieceKind.BISHOP || kind == PieceKind.ROOK || kind == PieceKind.QUEEN;
    }
}

record Square(int file, int rank) {
    boolean isOnBoard() {
        return file >= 0 && file < 8 && rank >= 0 && rank < 8;
    }

    Square offset(int fileDelta, int rankDelta) {
        return new Square(file + fileDelta, rank + rankDelta);
    }

    @Override
    public String toString() {
        return "" + (char) ('a' + file) + (rank + 1);
    }
}

record Move(Square from, Square to, boolean promotes) {
    @Override
    public String toString() {
        return from + "-" + to + (promotes ? "=Q" : "");
    }
}

// A player decides which of the legal moves to play; engines and humans both implement this.
interface Player {
    Move chooseMove(Board board, Color side, List<Move> legalMoves);
}

// Annotation types are listed as interfaces.
@interface Experimental {
    String reason() default "";
}

// MARK: - Board

final class Board {
    private final Piece[][] squares = new Piece[8][8];

    Board() {
        setUp();
    }

    // Copies are cheap and let the game test a move without touching the real position.
    Board copy() {
        Board clone = new Board();
        for (int file = 0; file < 8; file++) {
            for (int rank = 0; rank < 8; rank++) {
                clone.squares[file][rank] = squares[file][rank];
            }
        }
        return clone;
    }

    Optional<Piece> pieceAt(Square square) {
        return Optional.ofNullable(squares[square.file()][square.rank()]);
    }

    void place(Square square, Piece piece) {
        squares[square.file()][square.rank()] = piece;
    }

    private void setUp() {
        PieceKind[] backRank = {
            PieceKind.ROOK, PieceKind.KNIGHT, PieceKind.BISHOP, PieceKind.QUEEN,
            PieceKind.KING, PieceKind.BISHOP, PieceKind.KNIGHT, PieceKind.ROOK,
        };
        for (int file = 0; file < 8; file++) {
            place(new Square(file, 0), new Piece(Color.WHITE, backRank[file]));
            place(new Square(file, 1), new Piece(Color.WHITE, PieceKind.PAWN));
            place(new Square(file, 6), new Piece(Color.BLACK, PieceKind.PAWN));
            place(new Square(file, 7), new Piece(Color.BLACK, backRank[file]));
        }
    }

    // A pawn reaching the last rank is promoted to a queen automatically.
    void apply(Move move) {
        Piece moving = squares[move.from().file()][move.from().rank()];
        Piece placed = move.promotes() ? new Piece(moving.color(), PieceKind.QUEEN) : moving;
        place(move.to(), placed);
        place(move.from(), null);
    }

    Optional<Square> findKing(Color side) {
        for (int file = 0; file < 8; file++) {
            for (int rank = 0; rank < 8; rank++) {
                Piece piece = squares[file][rank];
                if (piece != null && piece.color() == side && piece.kind() == PieceKind.KING) {
                    return Optional.of(new Square(file, rank));
                }
            }
        }
        return Optional.empty();
    }
}

// MARK: - Move generation

// Pseudo-legal moves ignore whether the mover's own king ends up in check; the game filters those.
abstract class MoveGenerator {
    private static final int[][] KNIGHT_JUMPS = {
        {1, 2}, {2, 1}, {-1, 2}, {-2, 1}, {1, -2}, {2, -1}, {-1, -2}, {-2, -1},
    };

    static final int[][] DIAGONALS = {{1, 1}, {1, -1}, {-1, 1}, {-1, -1}};
    static final int[][] STRAIGHTS = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}};

    // Subclasses decide how the generated moves are ordered, for example best-first for an engine.
    protected abstract List<Move> order(List<Move> moves);

    public List<Move> generate(Board board, Color side) {
        List<Move> moves = new ArrayList<>();
        for (int file = 0; file < 8; file++) {
            for (int rank = 0; rank < 8; rank++) {
                Square from = new Square(file, rank);
                Optional<Piece> piece = board.pieceAt(from);
                if (piece.isPresent() && piece.get().color() == side) {
                    addMovesFor(board, from, piece.get(), moves);
                }
            }
        }
        return order(moves);
    }

    private void addMovesFor(Board board, Square from, Piece piece, List<Move> out) {
        switch (piece.kind()) {
            case PAWN -> addPawnMoves(board, from, piece, out);
            case KNIGHT -> addSteps(board, from, piece, KNIGHT_JUMPS, out);
            case BISHOP -> addRays(board, from, piece, DIAGONALS, out);
            case ROOK -> addRays(board, from, piece, STRAIGHTS, out);
            case QUEEN -> {
                addRays(board, from, piece, DIAGONALS, out);
                addRays(board, from, piece, STRAIGHTS, out);
            }
            case KING -> {
                addSteps(board, from, piece, DIAGONALS, out);
                addSteps(board, from, piece, STRAIGHTS, out);
            }
        }
    }

    // The signature spans several lines; it is recognized on the first one.
    private <T extends Piece> void addRays(
            Board board,
            Square from,
            T piece,
            int[][] directions,
            List<Move> out) {
        for (int[] direction : directions) {
            Square target = from.offset(direction[0], direction[1]);
            while (target.isOnBoard()) {
                Optional<Piece> occupant = board.pieceAt(target);
                if (occupant.isEmpty()) {
                    out.add(new Move(from, target, false));
                } else {
                    if (occupant.get().color() != piece.color()) {
                        out.add(new Move(from, target, false));
                    }
                    break;
                }
                target = target.offset(direction[0], direction[1]);
            }
        }
    }

    private void addSteps(Board board, Square from, Piece piece, int[][] steps, List<Move> out) {
        for (int[] step : steps) {
            Square target = from.offset(step[0], step[1]);
            if (!target.isOnBoard()) {
                continue;
            }
            Optional<Piece> occupant = board.pieceAt(target);
            if (occupant.isEmpty() || occupant.get().color() != piece.color()) {
                out.add(new Move(from, target, false));
            }
        }
    }

    private void addPawnMoves(Board board, Square from, Piece piece, List<Move> out) {
        int direction = piece.color().pawnDirection();
        int lastRank = piece.color() == Color.WHITE ? 7 : 0;
        Square ahead = from.offset(0, direction);
        if (ahead.isOnBoard() && board.pieceAt(ahead).isEmpty()) {
            out.add(new Move(from, ahead, ahead.rank() == lastRank));
            Square twoAhead = from.offset(0, 2 * direction);
            boolean onStartRank = from.rank() == (piece.color() == Color.WHITE ? 1 : 6);
            if (onStartRank && board.pieceAt(twoAhead).isEmpty()) {
                out.add(new Move(from, twoAhead, false));
            }
        }
        for (int fileDelta : new int[] {-1, 1}) {
            Square capture = from.offset(fileDelta, direction);
            if (capture.isOnBoard()
                    && board.pieceAt(capture).map(p -> p.color() != piece.color()).orElse(false)) {
                out.add(new Move(from, capture, capture.rank() == lastRank));
            }
        }
    }
}

// MARK: - Game

final class Game {
    private final Board board = new Board();
    private final List<Move> history = new ArrayList<>();
    private final MoveGenerator generator;
    private Color turn = Color.WHITE;

    // An anonymous subclass is enough when no special ordering is needed.
    Game() {
        this.generator = new MoveGenerator() {
            @Override
            protected List<Move> order(List<Move> moves) {
                return moves;
            }
        };
    }

    Color turn() {
        return turn;
    }

    // The king is attacked when any opposing pseudo-legal move lands on its square.
    boolean isInCheck(Board position, Color side) {
        Optional<Square> king = position.findKing(side);
        if (king.isEmpty()) {
            return false;
        }
        for (Move reply : generator.generate(position, side.opposite())) {
            if (reply.to().equals(king.get())) {
                return true;
            }
        }
        return false;
    }

    List<Move> legalMoves() {
        List<Move> legal = new ArrayList<>();
        for (Move candidate : generator.generate(board, turn)) {
            Board trial = board.copy();
            trial.apply(candidate);
            // FIXME: copying the whole board for every candidate is slow for deep searches
            if (!isInCheck(trial, turn)) {
                legal.add(candidate);
            }
        }
        return legal;
    }

    boolean isCheckmate() {
        return legalMoves().isEmpty() && isInCheck(board, turn);
    }

    boolean isStalemate() {
        return legalMoves().isEmpty() && !isInCheck(board, turn);
    }

    void play(Move move) {
        if (!legalMoves().contains(move)) {
            throw new IllegalArgumentException("Illegal move: " + move);
        }
        board.apply(move);
        history.add(move);
        turn = turn.opposite();
    }

    // The nested class keeps scoring details away from the public game API.
    static class Scorer {
        private static final int[] VALUES = {1, 3, 3, 5, 9, 0};

        int score(Board board, Color side) {
            int total = 0;
            for (int file = 0; file < 8; file++) {
                for (int rank = 0; rank < 8; rank++) {
                    Optional<Piece> piece = board.pieceAt(new Square(file, rank));
                    if (piece.isPresent()) {
                        int value = VALUES[piece.get().kind().ordinal()];
                        total += piece.get().color() == side ? value : -value;
                    }
                }
            }
            return total;
        }
    }

    public static void main(String[] args) {
        Game game = new Game();
        // TODO: read moves from standard input instead of playing the first legal move
        for (int ply = 0; ply < 10 && !game.isCheckmate(); ply++) {
            Move move = game.legalMoves().get(0);
            System.out.println(game.turn() + " plays " + move);
            game.play(move);
        }
    }
}
