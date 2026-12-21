// Sample TypeScript file for xmap.nvim: a small chess engine (board, move generation, game loop).
// Open it with `make test-ts` to see how the minimap renders each construct.
// (This header block should be suppressed in the minimap)

// MARK: - Model

export enum Color {
  White = "white",
  Black = "black",
}

export enum PieceKind {
  Pawn = "",
  Knight = "N",
  Bishop = "B",
  Rook = "R",
  Queen = "Q",
  King = "K",
}

export interface Piece {
  color: Color
  kind: PieceKind
}

export interface Square {
  file: number
  rank: number
}

export interface Move {
  from: Square
  to: Square
  promotes: boolean
}

// The outcome of asking the game to play a move.
export type MoveResult =
  | { ok: true; move: Move }
  | { ok: false; reason: string }

export type Listener = (move: Move) => void

// A player decides which of the legal moves to play; engines and humans both implement this.
export interface Player {
  chooseMove(board: Board, side: Color, legalMoves: Move[]): Move
}

const PIECE_VALUES: Record<PieceKind, number> = {
  [PieceKind.Pawn]: 1,
  [PieceKind.Knight]: 3,
  [PieceKind.Bishop]: 3,
  [PieceKind.Rook]: 5,
  [PieceKind.Queen]: 9,
  [PieceKind.King]: 0,
}

const DIAGONALS: Array<[number, number]> = [[1, 1], [1, -1], [-1, 1], [-1, -1]]
const STRAIGHTS: Array<[number, number]> = [[1, 0], [-1, 0], [0, 1], [0, -1]]
const KNIGHT_JUMPS: Array<[number, number]> = [
  [1, 2], [2, 1], [-1, 2], [-2, 1], [1, -2], [2, -1], [-1, -2], [-2, -1],
]

export function opposite(side: Color): Color {
  return side === Color.White ? Color.Black : Color.White
}

export const isOnBoard = (file: number, rank: number): boolean =>
  file >= 0 && file < 8 && rank >= 0 && rank < 8

export const squareName = (square: Square): string =>
  String.fromCharCode(97 + square.file) + (square.rank + 1)

// MARK: - Board

export class Board {
  private cells: Array<Piece | undefined> = new Array(64).fill(undefined)

  constructor() {
    this.setUp()
  }

  // Copies are cheap and let the game test a move without touching the real position.
  copy(): Board {
    const clone = new Board()
    clone.cells = [...this.cells]
    return clone
  }

  get(square: Square): Piece | undefined {
    return this.cells[square.rank * 8 + square.file]
  }

  set(square: Square, piece: Piece | undefined): void {
    this.cells[square.rank * 8 + square.file] = piece
  }

  get pieceCount(): number {
    return this.cells.filter(Boolean).length
  }

  private setUp(): void {
    const backRank = [
      PieceKind.Rook, PieceKind.Knight, PieceKind.Bishop, PieceKind.Queen,
      PieceKind.King, PieceKind.Bishop, PieceKind.Knight, PieceKind.Rook,
    ]
    for (let file = 0; file < 8; file++) {
      this.set({ file, rank: 0 }, { color: Color.White, kind: backRank[file] })
      this.set({ file, rank: 1 }, { color: Color.White, kind: PieceKind.Pawn })
      this.set({ file, rank: 6 }, { color: Color.Black, kind: PieceKind.Pawn })
      this.set({ file, rank: 7 }, { color: Color.Black, kind: backRank[file] })
    }
  }

  // A pawn reaching the last rank is promoted to a queen automatically.
  apply(move: Move): void {
    const moving = this.get(move.from)
    if (!moving) return
    this.set(move.to, move.promotes ? { ...moving, kind: PieceKind.Queen } : moving)
    this.set(move.from, undefined)
  }

  findKing(side: Color): Square | undefined {
    for (let file = 0; file < 8; file++) {
      for (let rank = 0; rank < 8; rank++) {
        const piece = this.get({ file, rank })
        if (piece?.color === side && piece.kind === PieceKind.King) {
          return { file, rank }
        }
      }
    }
    return undefined
  }
}

// MARK: - Move generation

// Pseudo-legal moves ignore whether the mover's own king ends up in check; the game filters those.
export function generate(board: Board, side: Color): Move[] {
  const moves: Move[] = []

  const add = (from: Square, to: Square, promotes = false) => {
    moves.push({ from, to, promotes })
  }

  const addRays = (from: Square, piece: Piece, directions: Array<[number, number]>) => {
    for (const [df, dr] of directions) {
      let target = { file: from.file + df, rank: from.rank + dr }
      while (isOnBoard(target.file, target.rank)) {
        const occupant = board.get(target)
        if (!occupant) {
          add(from, target)
        } else {
          if (occupant.color !== piece.color) add(from, target)
          break
        }
        target = { file: target.file + df, rank: target.rank + dr }
      }
    }
  }

  const addSteps = (from: Square, piece: Piece, steps: Array<[number, number]>) => {
    for (const [df, dr] of steps) {
      const target = { file: from.file + df, rank: from.rank + dr }
      if (isOnBoard(target.file, target.rank) && board.get(target)?.color !== piece.color) {
        add(from, target)
      }
    }
  }

  const addPawnMoves = (from: Square, piece: Piece) => {
    const direction = piece.color === Color.White ? 1 : -1
    const lastRank = piece.color === Color.White ? 7 : 0
    const startRank = piece.color === Color.White ? 1 : 6
    const ahead = { file: from.file, rank: from.rank + direction }
    if (isOnBoard(ahead.file, ahead.rank) && !board.get(ahead)) {
      add(from, ahead, ahead.rank === lastRank)
      const twoAhead = { file: from.file, rank: from.rank + 2 * direction }
      if (from.rank === startRank && !board.get(twoAhead)) add(from, twoAhead)
    }
    for (const delta of [-1, 1]) {
      const capture = { file: from.file + delta, rank: from.rank + direction }
      const victim = isOnBoard(capture.file, capture.rank) ? board.get(capture) : undefined
      if (victim && victim.color !== piece.color) add(from, capture, capture.rank === lastRank)
    }
  }

  for (let file = 0; file < 8; file++) {
    for (let rank = 0; rank < 8; rank++) {
      const from = { file, rank }
      const piece = board.get(from)
      if (!piece || piece.color !== side) continue
      switch (piece.kind) {
        case PieceKind.Pawn:
          addPawnMoves(from, piece)
          break
        case PieceKind.Knight:
          addSteps(from, piece, KNIGHT_JUMPS)
          break
        case PieceKind.Bishop:
          addRays(from, piece, DIAGONALS)
          break
        case PieceKind.Rook:
          addRays(from, piece, STRAIGHTS)
          break
        case PieceKind.Queen:
          addRays(from, piece, [...DIAGONALS, ...STRAIGHTS])
          break
        case PieceKind.King:
          addSteps(from, piece, [...DIAGONALS, ...STRAIGHTS])
          break
      }
    }
  }
  return moves
}

// MARK: - Game

export class Game {
  private board = new Board()
  private history: Move[] = []
  turn: Color = Color.White

  constructor(private readonly listener?: Listener) {}

  // The king is attacked when any opposing pseudo-legal move lands on its square.
  isInCheck(position: Board, side: Color): boolean {
    const king = position.findKing(side)
    if (!king) return false
    return generate(position, opposite(side)).some(
      (reply) => reply.to.file === king.file && reply.to.rank === king.rank,
    )
  }

  legalMoves(): Move[] {
    // FIXME: copying the whole board for every candidate is slow for deep searches
    return generate(this.board, this.turn).filter((candidate) => {
      const trial = this.board.copy()
      trial.apply(candidate)
      return !this.isInCheck(trial, this.turn)
    })
  }

  get isCheckmate(): boolean {
    return this.legalMoves().length === 0 && this.isInCheck(this.board, this.turn)
  }

  play(move: Move): MoveResult {
    const legal = this.legalMoves().some(
      (m) => squareName(m.from) === squareName(move.from) && squareName(m.to) === squareName(move.to),
    )
    if (!legal) return { ok: false, reason: "Illegal move" }
    this.board.apply(move)
    this.history.push(move)
    this.turn = opposite(this.turn)
    this.listener?.(move)
    return { ok: true, move }
  }

  // Arrow function properties are reported like methods.
  describeLast = (): string => {
    const last = this.history[this.history.length - 1]
    return last ? `${squareName(last.from)}-${squareName(last.to)}` : "no moves yet"
  }

  // MARK: - History
  // TODO: Add persistence for finished games
  // FIXME: Handle duplicate moves in the history
}

export namespace Notation {
  export function format(move: Move): string {
    return squareName(move.from) + "-" + squareName(move.to) + (move.promotes ? "=Q" : "")
  }

  export function material(board: Board, side: Color): number {
    let total = 0
    for (let file = 0; file < 8; file++) {
      for (let rank = 0; rank < 8; rank++) {
        const piece = board.get({ file, rank })
        if (piece) total += (piece.color === side ? 1 : -1) * PIECE_VALUES[piece.kind]
      }
    }
    return total
  }
}

// A player that always plays the first legal move.
export const firstMovePlayer: Player = {
  chooseMove: (_board, _side, legalMoves) => legalMoves[0],
}
