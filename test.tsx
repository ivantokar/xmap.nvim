// Sample TSX file for xmap.nvim: a React chessboard with click-to-move and a move list.
// Open it with `make test-tsx` to see how the minimap renders each construct.
// (This header block should be suppressed in the minimap)

import React from "react"

// MARK: - Model

type Color = "white" | "black"

type Piece = {
  color: Color
  letter: string
}

type Square = {
  file: number
  rank: number
}

type Props = {
  title: string
  initialTurn?: Color
  onMove?: (from: Square, to: Square) => void
}

const GLYPHS: Record<string, string> = {
  P: "♙", N: "♘", B: "♗", R: "♖", Q: "♕", K: "♔",
}

const BACK_RANK = ["R", "N", "B", "Q", "K", "B", "N", "R"]

// The starting position as a flat list of 64 cells, rank 1 first.
function initialCells(): Array<Piece | null> {
  const cells: Array<Piece | null> = new Array(64).fill(null)
  BACK_RANK.forEach((letter, file) => {
    cells[file] = { color: "white", letter }
    cells[8 + file] = { color: "white", letter: "P" }
    cells[48 + file] = { color: "black", letter: "P" }
    cells[56 + file] = { color: "black", letter }
  })
  return cells
}

const sameSquare = (a: Square | null, b: Square) => a !== null && a.file === b.file && a.rank === b.rank

// MARK: - Hooks

// A custom hook that owns the board state and exposes a single `move` action.
function useBoard(initialTurn: Color) {
  const [cells, setCells] = React.useState(initialCells)
  const [turn, setTurn] = React.useState<Color>(initialTurn)
  const [history, setHistory] = React.useState<string[]>([])

  const move = React.useCallback((from: Square, to: Square) => {
    setCells((current) => {
      const next = [...current]
      next[to.rank * 8 + to.file] = next[from.rank * 8 + from.file]
      next[from.rank * 8 + from.file] = null
      return next
    })
    setHistory((h) => [...h, `${from.file}${from.rank}-${to.file}${to.rank}`])
    setTurn((t) => (t === "white" ? "black" : "white"))
  }, [])

  return { cells, turn, history, move }
}

function useDocumentTitle(title: string) {
  React.useEffect(() => {
    document.title = title
  }, [title])
}

// MARK: - Components

type CellProps = {
  square: Square
  piece: Piece | null
  selected: boolean
  onSelect: (square: Square) => void
}

export function Cell({ square, piece, selected, onSelect }: CellProps) {
  const dark = (square.file + square.rank) % 2 === 0
  return (
    <button
      className={dark ? "cell dark" : "cell light"}
      aria-pressed={selected}
      onClick={() => onSelect(square)}
    >
      {piece ? GLYPHS[piece.letter] : ""}
    </button>
  )
}

// Memoized so that clicking one cell does not re-render the whole board.
export const MemoCell = React.memo((props: CellProps) => {
  return <Cell {...props} />
})

export const MoveList: React.FC<{ moves: string[] }> = ({ moves }) => {
  return (
    <ol>
      {moves.map((text, index) => (
        <li key={index}>{text}</li>
      ))}
    </ol>
  )
}

export const App: React.FC<Props> = (props) => {
  useDocumentTitle(props.title)

  const { cells, turn, history, move } = useBoard(props.initialTurn ?? "white")
  const [selected, setSelected] = React.useState<Square | null>(null)
  const pieceCount = React.useMemo(() => cells.filter(Boolean).length, [cells])

  const select = React.useCallback(
    (square: Square) => {
      if (selected && !sameSquare(selected, square)) {
        move(selected, square)
        props.onMove?.(selected, square)
        setSelected(null)
      } else {
        setSelected(square)
      }
    },
    [selected, move, props],
  )

  // FIXME: moves are not validated here, the engine in test.ts should be called first
  return (
    <main>
      <h1>{props.title}</h1>
      <p>
        {turn} to move, {pieceCount} pieces left
      </p>
      <section className="board">
        {cells.map((piece, index) => {
          const square = { file: index % 8, rank: Math.floor(index / 8) }
          return (
            <MemoCell
              key={index}
              square={square}
              piece={piece}
              selected={sameSquare(selected, square)}
              onSelect={select}
            />
          )
        })}
      </section>
      <MoveList moves={history} />
    </main>
  )
}

// MARK: - Store

// A tiny store for code that lives outside React, for example a network client.
class GameStore {
  private moves: string[] = []

  get count(): number {
    return this.moves.length
  }

  set latest(move: string) {
    this.moves.push(move)
  }

  clear(): void {
    this.moves = []
  }

  // TODO: persist finished games to localStorage
  onChange = (moves: string[]) => {
    this.moves = moves
  }
}

export const store = new GameStore()
