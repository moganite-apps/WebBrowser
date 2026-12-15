# Recompute the comparison offline from the chronological per-frame rows.
# Reject reordered, truncated or inconsistent blocks instead of pooling them.
import Base
import ./Profile.bend as P
import ./Suite.bend as S
import ./Timing.bend as M
import ./Check.bend as C

def number(s: String) -> U32:
  Maybe.default(&2, U32, U32.read(s), 999999)

def sample(fields: List<&2, String>) -> M.Sample:
  match fields:
    case a <> b <> c <> d <> Nil{}:
      M.Sample{number(a), number(b), number(c), number(d)}
    case _:
      M.Sample{999999, 0, 0, 0}

def line(s: String) -> List<&2, M.Sample>:
  List.foldr(~&2, ~String, ~List<&2, M.Sample>, ~(word => tail =>
    sample(String.split(word, '/')) <> tail), String.split(s, ' '), [])

def blocks(order: List<&2, P.Mode>, lines: List<&2, String>) -> IO(List<&2, P.Run>):
  match order lines:
    case Nil{} _:
      IO.pure(List<&2, P.Run>, [])
    case +mode <> rest header <> draw <> present <> other <> total <> a <> b <> c <> d <> e <> more:
      +rows = List.concat(&2, M.Sample, [line(a), line(b), line(c), line(d), line(e)])
      +ms = M.wall(rows)
      +want = "mode=" ++ P.name(mode) ++ " frames=120 elapsed_ms=" ++ U32.show(ms)
      do IO<List<&2, P.Run>>:
        C.assert(U32.is_eq(S.count(rows), 120) && String.eq(header, want), "block " ++ want)
        C.assert(String.eq(draw, M.report(~M.drawing, "draw", rows))
          && String.eq(present, M.report(~M.presenting, "present", rows))
          && String.eq(other, M.report(~M.other, "other", rows))
          && String.eq(total, M.report(~M.total, "total", rows)), "inconsistent phase summary")
        runs : List<&2, P.Run> <- blocks(rest, more)
        return P.Run{mode, ms, rows} <> runs
    case _ _:
      IO.die(List<&2, P.Run>, 1, "Incomplete timing log")

def parse(lines: List<&2, String>, u: String, order: List<&2, P.Mode>) -> IO(List<&2, P.Run>):
  match lines:
    case header <> rest:
      do IO<List<&2, P.Run>>:
        C.assert(String.starts_with(header, "scale=" ++ u ++ " "), "wrong scale")
        blocks(order, rest)
    case Nil{}:
      IO.die(List<&2, P.Run>, 1, "Empty timing log")

def close(pair: File & Result<&1, &1, U32 & String, String>) -> IO(String):
  (file, result) = pair
  do IO<String>:
    File.close(file)
    IO.pass(String, result)

def load(dir: String, prefix: String, +u: String, order: List<&2, P.Mode>) -> IO(List<&2, P.Run>):
  path = dir ++ "/" ++ prefix ++ "-" ++ u ++ "x.txt"
  do IO<List<&2, P.Run>>:
    file : File <- IO.try(File, File.open(path, "r"))
    pair : File & Result<&1, &1, U32 & String, String> <- File.read(file, 65536)
    data : String <- close(pair)
    parse(String.lines(data), u, order)

def times(runs: List<&2, P.Run>, +label: String) -> List<&2, U32>:
  match runs:
    case Nil{}:
      []
    case P.Run{mode, ms, rows} <> tail:
      head = Bool.pick(List<&2, U32>, String.eq(P.name(mode), label), [ms], [])
      List.append(&2, U32, head, times(tail, label))

# 12 blocks of 120 frames. Average the two central block means.
def group(+label: String, +runs: List<&2, P.Run>) -> IO(Unit):
  +rows = S.collect(runs, label)
  +ms = List.sort(~U32, ~U32.is_le, times(runs, label))
  a = Maybe.default(&2, U32, List.get(&2, U32, ms, 5n), 0)
  b = Maybe.default(&2, U32, List.get(&2, U32, ms, 6n), 0)
  median = (U32.to_f32((a + b : U32)) / 240.0 : F32)
  pauses = List.filter(~M.Sample, ~(s => U32.is_ge(M.presenting(s), 1000)), rows)
  do IO<Unit>:
    C.assert(U32.is_eq(S.count(rows), 1440), "incomplete group")
    IO.print(label ++ " frames=1440 median_block_ms_per_frame=" ++ F32.show(median)
      ++ " present_ge1000=" ++ U32.show(S.count(pauses)))
    M.summary(rows)

def review(+dir: String, +u: String) -> IO(Unit):
  do IO<Unit>:
    a : List<&2, P.Run> <- load(dir, "paired", u, S.schedule())
    b : List<&2, P.Run> <- load(dir, "reverse", u, List.reverse(&2, P.Mode, S.schedule()))
    +runs : List<&2, P.Run> <- IO.pure(List<&2, P.Run>, List.append(&2, P.Run, a, b))
    IO.print("scale=" ++ u)
    group("full", runs)
    group("partial", runs)
    group("reuse", runs)

def both(+dir: String) -> IO(Unit):
  do IO<Unit>:
    review(dir, "1")
    review(dir, "2")

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> Nil{}:
      both("experiments/redraw/profiles")
    case _ <> dir <> Nil{}:
      both(dir)
    case _:
      IO.die(Unit, 2, "Usage: review [directory]")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
