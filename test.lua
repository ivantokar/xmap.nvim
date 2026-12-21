-- Sample Lua file for xmap.nvim: a small chess engine (board, move generation, game loop).
-- Open it with `make test-lua` to see how the minimap renders each construct.
--
-- NOTE: Castling and en passant are left out on purpose to keep the sample readable.

local M = {}

-- MARK: - Model

local WHITE, BLACK = "white", "black"

-- The letter is what appears in algebraic notation; pawns have none.
local PIECE_LETTERS = { pawn = "", knight = "N", bishop = "B", rook = "R", queen = "Q", king = "K" }

local PIECE_VALUES = { pawn = 1, knight = 3, bishop = 3, rook = 5, queen = 9, king = 0 }

local DIAGONALS = { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
local STRAIGHTS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local KNIGHT_JUMPS = { { 1, 2 }, { 2, 1 }, { -1, 2 }, { -2, 1 }, { 1, -2 }, { 2, -1 }, { -1, -2 }, { -2, -1 } }

-- Global helper used by the examples at the bottom of the file.
function opposite(side)
  return side == WHITE and BLACK or WHITE
end

local function is_on_board(file, rank)
  return file >= 1 and file <= 8 and rank >= 1 and rank <= 8
end

-- Squares are written like "e2": a file letter followed by a rank digit.
local function square_name(file, rank)
  return string.char(string.byte("a") + file - 1) .. rank
end

-- MARK: - Board

-- Class-like table: `Board.new()` builds the starting position.
local Board = {}
Board.__index = Board

function Board.new()
  local self = setmetatable({ cells = {} }, Board)
  local back_rank = { "rook", "knight", "bishop", "queen", "king", "bishop", "knight", "rook" }
  for file = 1, 8 do
    self:set(file, 1, { color = WHITE, kind = back_rank[file] })
    self:set(file, 2, { color = WHITE, kind = "pawn" })
    self:set(file, 7, { color = BLACK, kind = "pawn" })
    self:set(file, 8, { color = BLACK, kind = back_rank[file] })
  end
  return self
end

-- Method-like function: the colon passes the board as `self`.
function Board:get(file, rank)
  return self.cells[rank * 8 + file]
end

function Board:set(file, rank, piece)
  self.cells[rank * 8 + file] = piece
end

-- Copies are cheap and let the game test a move without touching the real position.
function Board:copy()
  local clone = Board.new()
  clone.cells = {}
  for index, piece in pairs(self.cells) do
    clone.cells[index] = piece
  end
  return clone
end

-- A pawn reaching the last rank is promoted to a queen automatically.
function Board:apply(move)
  local moving = self:get(move.from.file, move.from.rank)
  if move.promotes then
    moving = { color = moving.color, kind = "queen" }
  end
  self:set(move.to.file, move.to.rank, moving)
  self:set(move.from.file, move.from.rank, nil)
end

function Board:find_king(side)
  for file = 1, 8 do
    for rank = 1, 8 do
      local piece = self:get(file, rank)
      if piece and piece.color == side and piece.kind == "king" then
        return file, rank
      end
    end
  end
  return nil
end

-- MARK: - Move generation

-- Pseudo-legal moves ignore whether the mover's own king ends up in check; the game filters those.
local function generate(board, side)
  local moves = {}

  -- Nested function: shared by every piece that moves along lines or in jumps.
  local function add(from_file, from_rank, to_file, to_rank, promotes)
    table.insert(moves, {
      from = { file = from_file, rank = from_rank },
      to = { file = to_file, rank = to_rank },
      promotes = promotes or false,
    })
  end

  local function add_rays(file, rank, piece, directions)
    for _, d in ipairs(directions) do
      local f, r = file + d[1], rank + d[2]
      while is_on_board(f, r) do
        local occupant = board:get(f, r)
        if occupant == nil then
          add(file, rank, f, r)
        else
          if occupant.color ~= piece.color then
            add(file, rank, f, r)
          end
          break
        end
        f, r = f + d[1], r + d[2]
      end
    end
  end

  local function add_steps(file, rank, piece, steps)
    for _, s in ipairs(steps) do
      local f, r = file + s[1], rank + s[2]
      local occupant = is_on_board(f, r) and board:get(f, r)
      if is_on_board(f, r) and (not occupant or occupant.color ~= piece.color) then
        add(file, rank, f, r)
      end
    end
  end

  local function add_pawn_moves(file, rank, piece)
    local direction = piece.color == WHITE and 1 or -1
    local last_rank = piece.color == WHITE and 8 or 1
    local start_rank = piece.color == WHITE and 2 or 7
    if is_on_board(file, rank + direction) and board:get(file, rank + direction) == nil then
      add(file, rank, file, rank + direction, rank + direction == last_rank)
      if rank == start_rank and board:get(file, rank + 2 * direction) == nil then
        add(file, rank, file, rank + 2 * direction)
      end
    end
    for _, delta in ipairs({ -1, 1 }) do
      local victim = is_on_board(file + delta, rank + direction) and board:get(file + delta, rank + direction)
      if victim and victim.color ~= piece.color then
        add(file, rank, file + delta, rank + direction, rank + direction == last_rank)
      end
    end
  end

  for file = 1, 8 do
    for rank = 1, 8 do
      local piece = board:get(file, rank)
      if piece and piece.color == side then
        if piece.kind == "pawn" then
          add_pawn_moves(file, rank, piece)
        elseif piece.kind == "knight" then
          add_steps(file, rank, piece, KNIGHT_JUMPS)
        elseif piece.kind == "bishop" then
          add_rays(file, rank, piece, DIAGONALS)
        elseif piece.kind == "rook" then
          add_rays(file, rank, piece, STRAIGHTS)
        elseif piece.kind == "queen" then
          add_rays(file, rank, piece, DIAGONALS)
          add_rays(file, rank, piece, STRAIGHTS)
        else
          add_steps(file, rank, piece, DIAGONALS)
          add_steps(file, rank, piece, STRAIGHTS)
        end
      end
    end
  end
  return moves
end

-- MARK: - Game

local Game = {}
Game.__index = Game

function Game.new()
  return setmetatable({ board = Board.new(), turn = WHITE, history = {} }, Game)
end

-- The king is attacked when any opposing pseudo-legal move lands on its square.
function Game:is_in_check(board, side)
  local king_file, king_rank = board:find_king(side)
  if not king_file then
    return false
  end
  for _, reply in ipairs(generate(board, opposite(side))) do
    if reply.to.file == king_file and reply.to.rank == king_rank then
      return true
    end
  end
  return false
end

function Game:legal_moves()
  local legal = {}
  for _, candidate in ipairs(generate(self.board, self.turn)) do
    -- FIXME: copying the whole board for every candidate is slow for deep searches
    local trial = self.board:copy()
    trial:apply(candidate)
    if not self:is_in_check(trial, self.turn) then
      table.insert(legal, candidate)
    end
  end
  return legal
end

function Game:is_checkmate()
  return #self:legal_moves() == 0 and self:is_in_check(self.board, self.turn)
end

function Game:play(move)
  self.board:apply(move)
  table.insert(self.history, move)
  self.turn = opposite(self.turn)
end

-- MARK: - Notation

--- Formats a move such as "e2-e4" or "e7-e8=Q".
--- @param move table
--- @return string
function M.format_move(move)
  local text = square_name(move.from.file, move.from.rank) .. "-" .. square_name(move.to.file, move.to.rank)
  return move.promotes and (text .. "=Q") or text
end

-- Material balance from the point of view of one side.
function M.material(board, side)
  local total = 0
  for file = 1, 8 do
    for rank = 1, 8 do
      local piece = board:get(file, rank)
      if piece then
        total = total + (piece.color == side and 1 or -1) * PIECE_VALUES[piece.kind]
      end
    end
  end
  return total
end

-- HACK: letters are only used by tests, keep the table exported until they migrate
M.letters = PIECE_LETTERS

-- WARNING: plays the first legal move for both sides, it is a demo and not a real opponent
function M.play_demo(plies)
  local game = Game.new()
  -- TODO: read moves from standard input instead of playing the first legal move
  for _ = 1, plies or 10 do
    local moves = game:legal_moves()
    if #moves == 0 then
      break
    end
    print(game.turn .. " plays " .. M.format_move(moves[1]))
    game:play(moves[1])
  end
  -- BUG: the demo never detects a draw by repetition
  return game
end

M.Board = Board
M.Game = Game

return M
