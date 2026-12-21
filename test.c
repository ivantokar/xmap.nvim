// Sample C file for xmap.nvim: a small chess engine (board, move generation, game loop).
// Open it with `make test-c` to see how the minimap renders each construct.
// NOTE: Castling and en passant are left out on purpose to keep the sample readable.

#include <stdio.h>
#include <string.h>

#define BOARD_SIZE 8
#define MAX_MOVES 256

// MARK: - Model

typedef enum Color {
  COLOR_WHITE = 0,
  COLOR_BLACK = 1,
} Color;

typedef enum PieceKind {
  KIND_NONE = 0,
  KIND_PAWN,
  KIND_KNIGHT,
  KIND_BISHOP,
  KIND_ROOK,
  KIND_QUEEN,
  KIND_KING,
} PieceKind;

typedef struct Piece {
  PieceKind kind;
  Color color;
} Piece;

typedef struct Move {
  int from_file, from_rank;
  int to_file, to_rank;
  int promotes;
} Move;

typedef struct Board {
  Piece cells[BOARD_SIZE][BOARD_SIZE];
} Board;

typedef struct MoveList {
  Move moves[MAX_MOVES];
  int count;
} MoveList;

static const int DIAGONALS[4][2] = {{1, 1}, {1, -1}, {-1, 1}, {-1, -1}};
static const int STRAIGHTS[4][2] = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}};
static const int KNIGHT_JUMPS[8][2] = {{1, 2}, {2, 1}, {-1, 2}, {-2, 1}, {1, -2}, {2, -1}, {-1, -2}, {-2, -1}};

// MARK: - Board

static int is_on_board(int file, int rank) {
  return file >= 0 && file < BOARD_SIZE && rank >= 0 && rank < BOARD_SIZE;
}

static Color opposite(Color side) {
  return side == COLOR_WHITE ? COLOR_BLACK : COLOR_WHITE;
}

void board_init(Board *board) {
  static const PieceKind back_rank[BOARD_SIZE] = {
    KIND_ROOK, KIND_KNIGHT, KIND_BISHOP, KIND_QUEEN, KIND_KING, KIND_BISHOP, KIND_KNIGHT, KIND_ROOK,
  };
  memset(board, 0, sizeof(*board));
  for (int file = 0; file < BOARD_SIZE; file++) {
    board->cells[file][0] = (Piece){back_rank[file], COLOR_WHITE};
    board->cells[file][1] = (Piece){KIND_PAWN, COLOR_WHITE};
    board->cells[file][6] = (Piece){KIND_PAWN, COLOR_BLACK};
    board->cells[file][7] = (Piece){back_rank[file], COLOR_BLACK};
  }
}

// A pawn reaching the last rank is promoted to a queen automatically.
void board_apply(Board *board, const Move *move) {
  Piece moving = board->cells[move->from_file][move->from_rank];
  if (move->promotes) {
    moving.kind = KIND_QUEEN;
  }
  board->cells[move->to_file][move->to_rank] = moving;
  memset(&board->cells[move->from_file][move->from_rank], 0, sizeof(Piece));
}

int board_find_king(const Board *board, Color side, int *file, int *rank) {
  for (int f = 0; f < BOARD_SIZE; f++) {
    for (int r = 0; r < BOARD_SIZE; r++) {
      Piece piece = board->cells[f][r];
      if (piece.kind == KIND_KING && piece.color == side) {
        *file = f;
        *rank = r;
        return 1;
      }
    }
  }
  return 0;
}

// MARK: - Move generation

static void add_move(MoveList *list, int ff, int fr, int tf, int tr, int promotes) {
  if (list->count < MAX_MOVES) {
    list->moves[list->count++] = (Move){ff, fr, tf, tr, promotes};
  }
}

static void add_rays(const Board *board, MoveList *list, int file, int rank, Piece piece, const int dirs[][2], int n) {
  for (int i = 0; i < n; i++) {
    int f = file + dirs[i][0];
    int r = rank + dirs[i][1];
    while (is_on_board(f, r)) {
      Piece occupant = board->cells[f][r];
      if (occupant.kind == KIND_NONE) {
        add_move(list, file, rank, f, r, 0);
      } else {
        if (occupant.color != piece.color) {
          add_move(list, file, rank, f, r, 0);
        }
        break;
      }
      f += dirs[i][0];
      r += dirs[i][1];
    }
  }
}

static void add_steps(const Board *board, MoveList *list, int file, int rank, Piece piece, const int steps[][2], int n) {
  for (int i = 0; i < n; i++) {
    int f = file + steps[i][0];
    int r = rank + steps[i][1];
    if (is_on_board(f, r) && (board->cells[f][r].kind == KIND_NONE || board->cells[f][r].color != piece.color)) {
      add_move(list, file, rank, f, r, 0);
    }
  }
}

static void add_pawn_moves(const Board *board, MoveList *list, int file, int rank, Piece piece) {
  int direction = piece.color == COLOR_WHITE ? 1 : -1;
  int last_rank = piece.color == COLOR_WHITE ? 7 : 0;
  int start_rank = piece.color == COLOR_WHITE ? 1 : 6;
  int ahead = rank + direction;
  if (is_on_board(file, ahead) && board->cells[file][ahead].kind == KIND_NONE) {
    add_move(list, file, rank, file, ahead, ahead == last_rank);
    if (rank == start_rank && board->cells[file][rank + 2 * direction].kind == KIND_NONE) {
      add_move(list, file, rank, file, rank + 2 * direction, 0);
    }
  }
  for (int delta = -1; delta <= 1; delta += 2) {
    int f = file + delta;
    if (is_on_board(f, ahead) && board->cells[f][ahead].kind != KIND_NONE && board->cells[f][ahead].color != piece.color) {
      add_move(list, file, rank, f, ahead, ahead == last_rank);
    }
  }
}

// Pseudo-legal moves ignore whether the mover's own king ends up in check.
void generate_moves(const Board *board, Color side, MoveList *list) {
  list->count = 0;
  for (int file = 0; file < BOARD_SIZE; file++) {
    for (int rank = 0; rank < BOARD_SIZE; rank++) {
      Piece piece = board->cells[file][rank];
      if (piece.kind == KIND_NONE || piece.color != side) {
        continue;
      }
      switch (piece.kind) {
        case KIND_PAWN:
          add_pawn_moves(board, list, file, rank, piece);
          break;
        case KIND_KNIGHT:
          add_steps(board, list, file, rank, piece, KNIGHT_JUMPS, 8);
          break;
        case KIND_BISHOP:
          add_rays(board, list, file, rank, piece, DIAGONALS, 4);
          break;
        case KIND_ROOK:
          add_rays(board, list, file, rank, piece, STRAIGHTS, 4);
          break;
        case KIND_QUEEN:
          add_rays(board, list, file, rank, piece, DIAGONALS, 4);
          add_rays(board, list, file, rank, piece, STRAIGHTS, 4);
          break;
        default:
          add_steps(board, list, file, rank, piece, DIAGONALS, 4);
          add_steps(board, list, file, rank, piece, STRAIGHTS, 4);
          break;
      }
    }
  }
}

// MARK: - Game

// The king is attacked when any opposing pseudo-legal move lands on its square.
int is_in_check(const Board *board, Color side) {
  int king_file = 0;
  int king_rank = 0;
  MoveList replies;
  if (!board_find_king(board, side, &king_file, &king_rank)) {
    return 0;
  }
  generate_moves(board, opposite(side), &replies);
  for (int i = 0; i < replies.count; i++) {
    if (replies.moves[i].to_file == king_file && replies.moves[i].to_rank == king_rank) {
      return 1;
    }
  }
  return 0;
}

int legal_moves(const Board *board, Color side, MoveList *out) {
  MoveList candidates;
  generate_moves(board, side, &candidates);
  out->count = 0;
  for (int i = 0; i < candidates.count; i++) {
    // FIXME: copying the whole board for every candidate is slow for deep searches
    Board trial = *board;
    board_apply(&trial, &candidates.moves[i]);
    if (!is_in_check(&trial, side)) {
      out->moves[out->count++] = candidates.moves[i];
    }
  }
  return out->count;
}

int main(void) {
  Board board;
  MoveList moves;
  Color turn = COLOR_WHITE;
  board_init(&board);
  // TODO: read moves from standard input instead of playing the first legal move
  for (int ply = 0; ply < 10 && legal_moves(&board, turn, &moves) > 0; ply++) {
    Move move = moves.moves[0];
    printf("%s plays %c%d-%c%d\n", turn == COLOR_WHITE ? "white" : "black",
           'a' + move.from_file, move.from_rank + 1, 'a' + move.to_file, move.to_rank + 1);
    board_apply(&board, &move);
    turn = opposite(turn);
  }
  return 0;
}
