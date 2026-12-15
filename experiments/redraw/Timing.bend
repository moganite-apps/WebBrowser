# Consecutive monotonic clock boundaries, in milliseconds. No floating
# point or formatting in the window loop. Keep zeroes and long waits.
import Base

type Sample is Data:
  Sample{setup: U32, draw: U32, present: U32, events: U32}

def elapsed(stop: Nat, start: Nat) -> U32:
  U32.from_nat(Nat.sub(stop, start))

def split(a: Nat, +b: Nat, +c: Nat, +d: Nat, e: Nat) -> Sample:
  Sample{elapsed(b, a), elapsed(c, b), elapsed(d, c), elapsed(e, d)}

def total(s: Sample) -> U32:
  Sample{a, b, c, d} = s
  (a + b + c + d : U32)

def drawing(s: Sample) -> U32:
  Sample{a, b, c, d} = s
  b

def presenting(s: Sample) -> U32:
  Sample{a, b, c, d} = s
  c

def other(s: Sample) -> U32:
  Sample{a, b, c, d} = s
  (a + d : U32)

def wall(rows: List<&2, Sample>) -> U32:
  List.foldl(~&2, ~Sample, ~U32, ~(n => s => U32.add(n, total(s))), rows, 0)

# Nearest rank on a sorted, nonempty series. Rank 1 is index 0.
def quantile(xs: List<&2, U32>, n: U32, percent: U32) -> U32:
  index = U32.to_nat(((n * percent - 1) / 100 : U32))
  Maybe.default(&2, U32, List.get(&2, U32, xs, index), 0)

type Stats is Data:
  Stats{sum: U32, p50: U32, p95: U32, peak: U32, slow: U32}

def stats(values: List<&2, U32>) -> Stats:
  +xs = List.sort(~U32, ~U32.is_le, values)
  +n = U32.from_nat(List.length(&2, U32, xs))
  long = List.filter(~U32, ~(x => U32.is_ge(x, 50)), xs)
  Stats{List.foldl(~&2, ~U32, ~U32, ~U32.add, xs, 0),
    quantile(xs, n, 50), quantile(xs, n, 95), quantile(xs, n, 100),
    U32.from_nat(List.length(&2, U32, long))}

def format(label: String, n: U32, values: Stats) -> String:
  Stats{+sum, mid, high, peak, slow} = values
  mean = (U32.to_f32(sum) / U32.to_f32(n) : F32)
  label ++ " sum=" ++ U32.show(sum) ++ " mean=" ++ F32.show(mean) ++ " p50=" ++ U32.show(mid)
    ++ " p95=" ++ U32.show(high) ++ " max=" ++ U32.show(peak) ++ " ge50=" ++ U32.show(slow)

def report(~column: Sample -> U32, label: String, +rows: List<&2, Sample>) -> String:
  n = U32.from_nat(List.length(&2, Sample, rows))
  xs = List.foldr(~&2, ~Sample, ~List<&2, U32>, ~(s => rest => column(s) <> rest), rows, [])
  format(label, n, stats(xs))

def summary(+rows: List<&2, Sample>) -> IO(Unit):
  do IO<Unit>:
    IO.print(report(~drawing, "draw", rows))
    IO.print(report(~presenting, "present", rows))
    IO.print(report(~other, "other", rows))
    IO.print(report(~total, "total", rows))
