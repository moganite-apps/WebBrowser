import Base
import ./Timing.bend as M
import ./Check.bend as C

def check_stats(values: M.Stats) -> IO(Unit):
  M.Stats{sum, mid, high, peak, slow} = values
  C.assert(U32.is_eq(sum, 1191) && U32.is_eq(mid, 8) && U32.is_eq(high, 50)
    && U32.is_eq(peak, 1002) && U32.is_eq(slow, 2), "nearest ranks and inclusive threshold")

def main() -> IO(Unit):
  +a = M.split(100n, 101n, 104n, 117n, 119n)
  +b = M.split(119n, 119n, 119n, 1121n, 1121n)
  do IO<Unit>:
    C.assert(U32.is_eq(M.drawing(a), 3) && U32.is_eq(M.presenting(a), 13)
      && U32.is_eq(M.other(a), 3), "phase boundaries")
    C.assert(U32.is_zero(M.drawing(b)) && U32.is_eq(M.presenting(b), 1002)
      && U32.is_eq(M.wall([a, b]), 1021), "zeroes, stalls and total")
    check_stats(M.stats([1002, 3, 0, 50, 1, 2, 3, 4, 5, 6,
      7, 8, 9, 10, 11, 12, 13, 14, 15, 16]))
    IO.print("PASS timing boundaries, totals, percentiles and long frames")
