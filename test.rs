//! Crate-level docs
use std::fmt;

// TODO: split into modules
pub const MAX: usize = 10;
static mut COUNTER: u32 = 0;

pub struct Point {
    x: f64,
    y: f64,
}

pub enum Shape {
    Circle(f64),
    Square(f64),
}

pub trait Area {
    fn area(&self) -> f64;
}

impl<T> fmt::Display for Wrapper<T>
where
    T: fmt::Debug,
{
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{:?}", self.0)
    }
}

impl Point {
    pub fn new(x: f64, y: f64) -> Self {
        Self { x, y }
    }

    pub(crate) async unsafe fn run(&self) {}
}

pub mod util {
    pub const fn square(x: u32) -> u32 {
        return x * x;
    }
}

type Alias = Vec<u8>;

macro_rules! twice {
    ($e:expr) => { $e * 2 };
}

extern "C" fn callback() {}

fn main() {
    println!("hi");
}
