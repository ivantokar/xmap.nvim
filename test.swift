// Sample Swift file for xmap.nvim: a small chess engine (board, move generation, game loop).
// Open it with `make test-swift` to see how the minimap renders each construct.
//
// NOTE: Castling and en passant are left out on purpose to keep the sample readable.

import Foundation

// MARK: - Model

// The two sides. Each side knows its opponent and which way its pawns move.
enum Color {
    case white
    case black

    var opposite: Color {
        return self == .white ? .black : .white
    }

    var pawnDirection: Int {
        return self == .white ? 1 : -1
    }
}

// The letter is what appears in algebraic notation; pawns have none.
enum PieceKind: Character {
    case pawn = " "
    case knight = "N"
    case bishop = "B"
    case rook = "R"
    case queen = "Q"
    case king = "K"

    var value: Int {
        switch self {
        case .pawn: return 1
        case .knight, .bishop: return 3
        case .rook: return 5
        case .queen: return 9
        case .king: return 0
        }
    }
}

struct Piece: Equatable {
    let color: Color
    let kind: PieceKind

    var isSlider: Bool {
        return kind == .bishop || kind == .rook || kind == .queen
    }
}

struct Square: Hashable {
    let file: Int
    let rank: Int

    var isOnBoard: Bool {
        return (0..<8).contains(file) && (0..<8).contains(rank)
    }

    func offset(_ fileDelta: Int, _ rankDelta: Int) -> Square {
        return Square(file: file + fileDelta, rank: rank + rankDelta)
    }
}

struct Move: Equatable {
    let from: Square
    let to: Square
    var promotes = false
}

// The outcome of asking the game to play a move.
enum MoveResult {
    case played(Move)
    case rejected(String)
}

// A player decides which of the legal moves to play; engines and humans both conform.
protocol Player {
    func chooseMove(board: Board, side: Color, legalMoves: [Move]) -> Move
}

// MARK: - Board

struct Board {
    private var squares: [Square: Piece] = [:]

    // The starting position.
    init() {
        let backRank: [PieceKind] = [.rook, .knight, .bishop, .queen, .king, .bishop, .knight, .rook]
        for file in 0..<8 {
            squares[Square(file: file, rank: 0)] = Piece(color: .white, kind: backRank[file])
            squares[Square(file: file, rank: 1)] = Piece(color: .white, kind: .pawn)
            squares[Square(file: file, rank: 6)] = Piece(color: .black, kind: .pawn)
            squares[Square(file: file, rank: 7)] = Piece(color: .black, kind: backRank[file])
        }
    }

    func piece(at square: Square) -> Piece? {
        return squares[square]
    }

    func squares(of side: Color) -> [Square] {
        return squares.filter { $0.value.color == side }.map { $0.key }
    }

    // A pawn reaching the last rank is promoted to a queen automatically.
    mutating func apply(_ move: Move) {
        guard let moving = squares[move.from] else { return }
        squares[move.to] = move.promotes ? Piece(color: moving.color, kind: .queen) : moving
        squares[move.from] = nil
    }

    func kingSquare(of side: Color) -> Square? {
        return squares.first { $0.value == Piece(color: side, kind: .king) }?.key
    }
}

// MARK: - Move generation

enum Directions {
    static let diagonals = [(1, 1), (1, -1), (-1, 1), (-1, -1)]
    static let straights = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    static let knightJumps = [(1, 2), (2, 1), (-1, 2), (-2, 1), (1, -2), (2, -1), (-1, -2), (-2, -1)]
}

// Pseudo-legal moves ignore whether the mover's own king ends up in check; the game filters those.
struct MoveGenerator {
    func generate(on board: Board, for side: Color) -> [Move] {
        var moves: [Move] = []
        for from in board.squares(of: side) {
            guard let piece = board.piece(at: from) else { continue }
            moves += movesFor(piece, at: from, on: board)
        }
        return moves
    }

    private func movesFor(_ piece: Piece, at from: Square, on board: Board) -> [Move] {
        switch piece.kind {
        case .pawn:
            return pawnMoves(piece, at: from, on: board)
        case .knight:
            return steps(Directions.knightJumps, piece, at: from, on: board)
        case .bishop:
            return rays(Directions.diagonals, piece, at: from, on: board)
        case .rook:
            return rays(Directions.straights, piece, at: from, on: board)
        case .queen:
            return rays(Directions.diagonals + Directions.straights, piece, at: from, on: board)
        case .king:
            return steps(Directions.diagonals + Directions.straights, piece, at: from, on: board)
        }
    }

    private func rays(_ directions: [(Int, Int)], _ piece: Piece, at from: Square, on board: Board) -> [Move] {
        var moves: [Move] = []
        for (df, dr) in directions {
            var target = from.offset(df, dr)
            while target.isOnBoard {
                if let occupant = board.piece(at: target) {
                    if occupant.color != piece.color {
                        moves.append(Move(from: from, to: target))
                    }
                    break
                }
                moves.append(Move(from: from, to: target))
                target = target.offset(df, dr)
            }
        }
        return moves
    }

    private func steps(_ steps: [(Int, Int)], _ piece: Piece, at from: Square, on board: Board) -> [Move] {
        return steps
            .map { from.offset($0.0, $0.1) }
            .filter { $0.isOnBoard && board.piece(at: $0)?.color != piece.color }
            .map { Move(from: from, to: $0) }
    }

    private func pawnMoves(_ piece: Piece, at from: Square, on board: Board) -> [Move] {
        let direction = piece.color.pawnDirection
        let lastRank = piece.color == .white ? 7 : 0
        let startRank = piece.color == .white ? 1 : 6
        var moves: [Move] = []

        // A local function keeps the promotion rule in one place.
        func move(to target: Square) -> Move {
            return Move(from: from, to: target, promotes: target.rank == lastRank)
        }

        let ahead = from.offset(0, direction)
        if ahead.isOnBoard && board.piece(at: ahead) == nil {
            moves.append(move(to: ahead))
            let twoAhead = from.offset(0, 2 * direction)
            if from.rank == startRank && board.piece(at: twoAhead) == nil {
                moves.append(move(to: twoAhead))
            }
        }
        for fileDelta in [-1, 1] {
            let capture = from.offset(fileDelta, direction)
            if capture.isOnBoard, let victim = board.piece(at: capture), victim.color != piece.color {
                moves.append(move(to: capture))
            }
        }
        return moves
    }
}

// MARK: - Game

final class Game {
    private(set) var board = Board()
    private(set) var turn: Color = .white
    private var history: [Move] = []
    private let generator = MoveGenerator()

    // Called after every move, for example to redraw a board.
    var onMove: ((Move) -> Void)?

    init(onMove: ((Move) -> Void)? = nil) {
        self.onMove = onMove
    }

    deinit {
        print("Game finished after \(history.count) moves")
    }

    // The king is attacked when any opposing pseudo-legal move lands on its square.
    func isInCheck(_ position: Board, side: Color) -> Bool {
        guard let king = position.kingSquare(of: side) else { return false }
        return generator.generate(on: position, for: side.opposite).contains { $0.to == king }
    }

    func legalMoves() -> [Move] {
        return generator.generate(on: board, for: turn).filter { candidate in
            // FIXME: copying the whole board for every candidate is slow for deep searches
            var trial = board
            trial.apply(candidate)
            return !isInCheck(trial, side: turn)
        }
    }

    var isCheckmate: Bool {
        return legalMoves().isEmpty && isInCheck(board, side: turn)
    }

    var isStalemate: Bool {
        return legalMoves().isEmpty && !isInCheck(board, side: turn)
    }

    func play(_ move: Move) -> MoveResult {
        guard legalMoves().contains(move) else {
            return .rejected("Illegal move")
        }
        board.apply(move)
        history.append(move)
        turn = turn.opposite
        onMove?(move)
        return .played(move)
    }
}

// MARK: - Notation

extension Square: CustomStringConvertible {
    var description: String {
        let files = Array("abcdefgh")
        return "\(files[file])\(rank + 1)"
    }
}

extension Move: CustomStringConvertible {
    var description: String {
        return "\(from)-\(to)" + (promotes ? "=Q" : "")
    }
}

// Generic helper that keeps the first legal move of a collection, or reports why there is none.
func firstMove<T: Collection>(of moves: T) -> Result<T.Element, Error> where T.Element == Move {
    if let first = moves.first {
        return .success(first)
    }
    return .failure(NSError(domain: "chess", code: 1))
}

// A player that always plays the first legal move.
struct FirstMovePlayer: Player {
    func chooseMove(board: Board, side: Color, legalMoves: [Move]) -> Move {
        return legalMoves[0]
    }
}

func playDemoGame() {
    let game = Game(onMove: { print("played \($0)") })
    let player = FirstMovePlayer()
    // TODO: read moves from standard input instead of playing the first legal move
    for _ in 0..<10 where !game.isCheckmate {
        let move = player.chooseMove(board: game.board, side: game.turn, legalMoves: game.legalMoves())
        _ = game.play(move)
    }
}
