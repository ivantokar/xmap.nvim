// Sample C++ file for xmap.nvim: a small chess engine (board, move generation, game loop).
// Open it with `make test-cpp` to see how the minimap renders each construct.
// NOTE: Castling and en passant are left out on purpose to keep the sample readable.

#include <array>
#include <iostream>
#include <optional>
#include <string>
#include <utility>
#include <vector>

#define ENGINE_VERSION "1.0.0"

namespace chess {

// MARK: - Model

enum class Color { White, Black };

enum class PieceKind { Pawn, Knight, Bishop, Rook, Queen, King };

inline Color opposite(Color side) {
  return side == Color::White ? Color::Black : Color::White;
}

struct Piece {
  Color color;
  PieceKind kind;
};

struct Square {
  int file;
  int rank;

  bool isOnBoard() const {
    return file >= 0 && file < 8 && rank >= 0 && rank < 8;
  }

  Square offset(int fileDelta, int rankDelta) const {
    return {file + fileDelta, rank + rankDelta};
  }

  bool operator==(const Square& other) const {
    return file == other.file && rank == other.rank;
  }
};

struct Move {
  Square from;
  Square to;
  bool promotes = false;
};

using Direction = std::pair<int, int>;

const std::vector<Direction> kDiagonals = {{1, 1}, {1, -1}, {-1, 1}, {-1, -1}};
const std::vector<Direction> kStraights = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}};
const std::vector<Direction> kKnightJumps = {{1, 2}, {2, 1}, {-1, 2}, {-2, 1}, {1, -2}, {2, -1}, {-1, -2}, {-2, -1}};

// MARK: - Board

class Board {
 public:
  Board() {
    const std::array<PieceKind, 8> backRank = {PieceKind::Rook, PieceKind::Knight, PieceKind::Bishop,
                                               PieceKind::Queen, PieceKind::King, PieceKind::Bishop,
                                               PieceKind::Knight, PieceKind::Rook};
    for (int file = 0; file < 8; ++file) {
      set({file, 0}, Piece{Color::White, backRank[file]});
      set({file, 1}, Piece{Color::White, PieceKind::Pawn});
      set({file, 6}, Piece{Color::Black, PieceKind::Pawn});
      set({file, 7}, Piece{Color::Black, backRank[file]});
    }
  }

  std::optional<Piece> at(const Square& square) const {
    return cells_[square.rank][square.file];
  }

  void set(const Square& square, std::optional<Piece> piece) {
    cells_[square.rank][square.file] = piece;
  }

  // A pawn reaching the last rank is promoted to a queen automatically.
  void apply(const Move& move) {
    std::optional<Piece> moving = at(move.from);
    if (moving && move.promotes) {
      moving->kind = PieceKind::Queen;
    }
    set(move.to, moving);
    set(move.from, std::nullopt);
  }

  std::optional<Square> findKing(Color side) const {
    for (int file = 0; file < 8; ++file) {
      for (int rank = 0; rank < 8; ++rank) {
        auto piece = at({file, rank});
        if (piece && piece->color == side && piece->kind == PieceKind::King) {
          return Square{file, rank};
        }
      }
    }
    return std::nullopt;
  }

 private:
  std::array<std::array<std::optional<Piece>, 8>, 8> cells_{};
};

// MARK: - Move generation

// Pseudo-legal moves ignore whether the mover's own king ends up in check; the game filters those.
class MoveGenerator {
 public:
  explicit MoveGenerator(const Board& board) : board_(board) {}

  std::vector<Move> generate(Color side) const {
    std::vector<Move> moves;
    for (int file = 0; file < 8; ++file) {
      for (int rank = 0; rank < 8; ++rank) {
        const Square from{file, rank};
        auto piece = board_.at(from);
        if (!piece || piece->color != side) {
          continue;
        }
        switch (piece->kind) {
          case PieceKind::Pawn:
            addPawnMoves(from, *piece, moves);
            break;
          case PieceKind::Knight:
            addSteps(from, *piece, kKnightJumps, moves);
            break;
          case PieceKind::Bishop:
            addRays(from, *piece, kDiagonals, moves);
            break;
          case PieceKind::Rook:
            addRays(from, *piece, kStraights, moves);
            break;
          case PieceKind::Queen:
            addRays(from, *piece, kDiagonals, moves);
            addRays(from, *piece, kStraights, moves);
            break;
          case PieceKind::King:
            addSteps(from, *piece, kDiagonals, moves);
            addSteps(from, *piece, kStraights, moves);
            break;
        }
      }
    }
    return moves;
  }

 private:
  void addRays(const Square& from, const Piece& piece, const std::vector<Direction>& dirs,
               std::vector<Move>& out) const {
    for (const auto& [df, dr] : dirs) {
      Square target = from.offset(df, dr);
      while (target.isOnBoard()) {
        auto occupant = board_.at(target);
        if (!occupant) {
          out.push_back({from, target});
        } else {
          if (occupant->color != piece.color) {
            out.push_back({from, target});
          }
          break;
        }
        target = target.offset(df, dr);
      }
    }
  }

  void addSteps(const Square& from, const Piece& piece, const std::vector<Direction>& steps,
                std::vector<Move>& out) const {
    for (const auto& [df, dr] : steps) {
      Square target = from.offset(df, dr);
      if (!target.isOnBoard()) {
        continue;
      }
      auto occupant = board_.at(target);
      if (!occupant || occupant->color != piece.color) {
        out.push_back({from, target});
      }
    }
  }

  void addPawnMoves(const Square& from, const Piece& piece, std::vector<Move>& out) const {
    const int direction = piece.color == Color::White ? 1 : -1;
    const int lastRank = piece.color == Color::White ? 7 : 0;
    const int startRank = piece.color == Color::White ? 1 : 6;
    const Square ahead = from.offset(0, direction);
    if (ahead.isOnBoard() && !board_.at(ahead)) {
      out.push_back({from, ahead, ahead.rank == lastRank});
      const Square twoAhead = from.offset(0, 2 * direction);
      if (from.rank == startRank && !board_.at(twoAhead)) {
        out.push_back({from, twoAhead});
      }
    }
    for (int delta : {-1, 1}) {
      const Square capture = from.offset(delta, direction);
      if (capture.isOnBoard()) {
        auto victim = board_.at(capture);
        if (victim && victim->color != piece.color) {
          out.push_back({from, capture, capture.rank == lastRank});
        }
      }
    }
  }

  const Board& board_;
};

// MARK: - Game

class Game {
 public:
  Color turn() const { return turn_; }

  // The king is attacked when any opposing pseudo-legal move lands on its square.
  bool isInCheck(const Board& position, Color side) const {
    auto king = position.findKing(side);
    if (!king) {
      return false;
    }
    for (const Move& reply : MoveGenerator(position).generate(opposite(side))) {
      if (reply.to == *king) {
        return true;
      }
    }
    return false;
  }

  std::vector<Move> legalMoves() const {
    std::vector<Move> legal;
    for (const Move& candidate : MoveGenerator(board_).generate(turn_)) {
      // BUG: copying the whole board for every candidate is slow for deep searches
      Board trial = board_;
      trial.apply(candidate);
      if (!isInCheck(trial, turn_)) {
        legal.push_back(candidate);
      }
    }
    return legal;
  }

  bool isCheckmate() const {
    return legalMoves().empty() && isInCheck(board_, turn_);
  }

  void play(const Move& move) {
    board_.apply(move);
    history_.push_back(move);
    turn_ = opposite(turn_);
  }

 private:
  Board board_;
  std::vector<Move> history_;
  Color turn_ = Color::White;
};

// A generic helper that formats any container of moves, for example for logging.
template <typename Container>
std::string describe(const Container& moves) {
  std::string text;
  for (const Move& move : moves) {
    text += static_cast<char>('a' + move.from.file);
    text += std::to_string(move.from.rank + 1);
    text += '-';
    text += static_cast<char>('a' + move.to.file);
    text += std::to_string(move.to.rank + 1);
    text += ' ';
  }
  return text;
}

}  // namespace chess

int main() {
  chess::Game game;
  // TODO: read moves from standard input instead of playing the first legal move
  for (int ply = 0; ply < 10 && !game.isCheckmate(); ++ply) {
    game.play(game.legalMoves().front());
  }
  std::cout << "engine " << ENGINE_VERSION << " finished\n";
  return 0;
}
