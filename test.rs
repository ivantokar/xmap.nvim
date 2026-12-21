//! Sample Rust file for xmap.nvim: a small chess engine (board, move generation, game loop).
//! Open it with `make test-rust` to see how the minimap renders each construct.
//!
//! NOTE: Castling and en passant are left out on purpose to keep the sample readable.
#![allow(dead_code)]

use std::fmt;

// MARK: - Model

pub const BOARD_SIZE: usize = 8;

// A counter of searched positions; `static mut` shows up like any other static.
static mut NODES: u64 = 0;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Color {
    White,
    Black,
}

impl Color {
    pub fn opposite(self) -> Color {
        match self {
            Color::White => Color::Black,
            Color::Black => Color::White,
        }
    }

    pub fn pawn_direction(self) -> i32 {
        if self == Color::White { 1 } else { -1 }
    }
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum PieceKind {
    Pawn,
    Knight,
    Bishop,
    Rook,
    Queen,
    King,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Piece {
    pub color: Color,
    pub kind: PieceKind,
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Square {
    pub file: i32,
    pub rank: i32,
}

impl Square {
    pub const fn new(file: i32, rank: i32) -> Square {
        Square { file, rank }
    }

    pub fn is_on_board(self) -> bool {
        (0..8).contains(&self.file) && (0..8).contains(&self.rank)
    }

    pub fn offset(self, file_delta: i32, rank_delta: i32) -> Square {
        Square::new(self.file + file_delta, self.rank + rank_delta)
    }
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub struct Move {
    pub from: Square,
    pub to: Square,
    pub promotes: bool,
}

type Direction = (i32, i32);

const DIAGONALS: [Direction; 4] = [(1, 1), (1, -1), (-1, 1), (-1, -1)];
const STRAIGHTS: [Direction; 4] = [(1, 0), (-1, 0), (0, 1), (0, -1)];
const KNIGHT_JUMPS: [Direction; 8] = [(1, 2), (2, 1), (-1, 2), (-2, 1), (1, -2), (2, -1), (-1, -2), (-2, -1)];

// A player decides which of the legal moves to play; engines and humans both implement this.
pub trait Player {
    fn choose_move(&self, board: &Board, side: Color, legal_moves: &[Move]) -> Move;
}

// MARK: - Board

#[derive(Clone)]
pub struct Board {
    cells: [[Option<Piece>; 8]; 8],
}

impl Board {
    pub fn new() -> Self {
        let back_rank = [
            PieceKind::Rook,
            PieceKind::Knight,
            PieceKind::Bishop,
            PieceKind::Queen,
            PieceKind::King,
            PieceKind::Bishop,
            PieceKind::Knight,
            PieceKind::Rook,
        ];
        let mut board = Board { cells: [[None; 8]; 8] };
        for file in 0..8 {
            board.cells[file][0] = Some(Piece { color: Color::White, kind: back_rank[file] });
            board.cells[file][1] = Some(Piece { color: Color::White, kind: PieceKind::Pawn });
            board.cells[file][6] = Some(Piece { color: Color::Black, kind: PieceKind::Pawn });
            board.cells[file][7] = Some(Piece { color: Color::Black, kind: back_rank[file] });
        }
        board
    }

    pub fn at(&self, square: Square) -> Option<Piece> {
        self.cells[square.file as usize][square.rank as usize]
    }

    // A pawn reaching the last rank is promoted to a queen automatically.
    pub fn apply(&mut self, mv: Move) {
        let mut moving = self.at(mv.from);
        if let Some(piece) = moving.as_mut() {
            if mv.promotes {
                piece.kind = PieceKind::Queen;
            }
        }
        self.cells[mv.to.file as usize][mv.to.rank as usize] = moving;
        self.cells[mv.from.file as usize][mv.from.rank as usize] = None;
    }

    pub fn find_king(&self, side: Color) -> Option<Square> {
        for file in 0..8 {
            for rank in 0..8 {
                let square = Square::new(file, rank);
                if self.at(square) == Some(Piece { color: side, kind: PieceKind::King }) {
                    return Some(square);
                }
            }
        }
        None
    }
}

// MARK: - Move generation

// Pseudo-legal moves ignore whether the mover's own king ends up in check; the game filters those.
pub fn generate(board: &Board, side: Color) -> Vec<Move> {
    let mut moves = Vec::new();
    for file in 0..8 {
        for rank in 0..8 {
            let from = Square::new(file, rank);
            let Some(piece) = board.at(from) else { continue };
            if piece.color != side {
                continue;
            }
            match piece.kind {
                PieceKind::Pawn => add_pawn_moves(board, from, piece, &mut moves),
                PieceKind::Knight => add_steps(board, from, piece, &KNIGHT_JUMPS, &mut moves),
                PieceKind::Bishop => add_rays(board, from, piece, &DIAGONALS, &mut moves),
                PieceKind::Rook => add_rays(board, from, piece, &STRAIGHTS, &mut moves),
                PieceKind::Queen => {
                    add_rays(board, from, piece, &DIAGONALS, &mut moves);
                    add_rays(board, from, piece, &STRAIGHTS, &mut moves);
                }
                PieceKind::King => {
                    add_steps(board, from, piece, &DIAGONALS, &mut moves);
                    add_steps(board, from, piece, &STRAIGHTS, &mut moves);
                }
            }
        }
    }
    moves
}

fn add_rays(board: &Board, from: Square, piece: Piece, dirs: &[Direction], out: &mut Vec<Move>) {
    for &(df, dr) in dirs {
        let mut target = from.offset(df, dr);
        while target.is_on_board() {
            match board.at(target) {
                None => out.push(Move { from, to: target, promotes: false }),
                Some(occupant) => {
                    if occupant.color != piece.color {
                        out.push(Move { from, to: target, promotes: false });
                    }
                    break;
                }
            }
            target = target.offset(df, dr);
        }
    }
}

fn add_steps(board: &Board, from: Square, piece: Piece, steps: &[Direction], out: &mut Vec<Move>) {
    for &(df, dr) in steps {
        let target = from.offset(df, dr);
        if target.is_on_board() && board.at(target).map_or(true, |p| p.color != piece.color) {
            out.push(Move { from, to: target, promotes: false });
        }
    }
}

fn add_pawn_moves(board: &Board, from: Square, piece: Piece, out: &mut Vec<Move>) {
    let direction = piece.color.pawn_direction();
    let last_rank = if piece.color == Color::White { 7 } else { 0 };
    let start_rank = if piece.color == Color::White { 1 } else { 6 };
    let ahead = from.offset(0, direction);
    if ahead.is_on_board() && board.at(ahead).is_none() {
        out.push(Move { from, to: ahead, promotes: ahead.rank == last_rank });
        let two_ahead = from.offset(0, 2 * direction);
        if from.rank == start_rank && board.at(two_ahead).is_none() {
            out.push(Move { from, to: two_ahead, promotes: false });
        }
    }
    for delta in [-1, 1] {
        let capture = from.offset(delta, direction);
        if capture.is_on_board() && board.at(capture).map_or(false, |p| p.color != piece.color) {
            out.push(Move { from, to: capture, promotes: capture.rank == last_rank });
        }
    }
}

// MARK: - Game

pub struct Game {
    board: Board,
    turn: Color,
    history: Vec<Move>,
}

impl Game {
    pub fn new() -> Self {
        Game { board: Board::new(), turn: Color::White, history: Vec::new() }
    }

    // The king is attacked when any opposing pseudo-legal move lands on its square.
    pub fn is_in_check(&self, position: &Board, side: Color) -> bool {
        match position.find_king(side) {
            Some(king) => generate(position, side.opposite()).iter().any(|reply| reply.to == king),
            None => false,
        }
    }

    pub fn legal_moves(&self) -> Vec<Move> {
        generate(&self.board, self.turn)
            .into_iter()
            .filter(|&candidate| {
                // FIXME: cloning the whole board for every candidate is slow for deep searches
                let mut trial = self.board.clone();
                trial.apply(candidate);
                unsafe { NODES += 1 };
                !self.is_in_check(&trial, self.turn)
            })
            .collect()
    }

    pub fn play(&mut self, mv: Move) {
        self.board.apply(mv);
        self.history.push(mv);
        self.turn = self.turn.opposite();
    }

    pub(crate) async unsafe fn analyze(&self, _depth: u32) -> u64 {
        NODES
    }
}

impl<T> fmt::Display for Wrapper<T>
where
    T: fmt::Debug,
{
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{:?}", self.0)
    }
}

pub struct Wrapper<T>(pub T);

// MARK: - Notation

pub mod notation {
    use super::{Move, Square};

    pub const fn file_letter(file: i32) -> char {
        (b'a' + file as u8) as char
    }

    pub fn square(sq: Square) -> String {
        format!("{}{}", file_letter(sq.file), sq.rank + 1)
    }

    pub fn format(mv: Move) -> String {
        format!("{}-{}{}", square(mv.from), square(mv.to), if mv.promotes { "=Q" } else { "" })
    }
}

type MoveList = Vec<Move>;

macro_rules! plies {
    ($game:expr, $n:expr) => {
        for _ in 0..$n {
            if let Some(&mv) = $game.legal_moves().first() {
                println!("{}", notation::format(mv));
                $game.play(mv);
            }
        }
    };
}

extern "C" fn engine_version() -> u32 {
    1
}

fn main() {
    let mut game = Game::new();
    // TODO: read moves from standard input instead of playing the first legal move
    plies!(game, 10);
    println!("engine version {}", engine_version());
}
