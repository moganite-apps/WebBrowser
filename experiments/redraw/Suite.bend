# Hold the window open across all six orderings. Each mode occupies
# every position twice, with a fresh warm-up before each timed block.
import Base
import ./Profile.bend as P
import ./Timing.bend as M
import ./Check.bend as C

def schedule() -> List<&2, P.Mode>:
  [P.Full{}, P.Partial{}, P.Reuse{},
   P.Partial{}, P.Reuse{}, P.Full{},
   P.Reuse{}, P.Full{}, P.Partial{},
   P.Full{}, P.Reuse{}, P.Partial{},
   P.Reuse{}, P.Partial{}, P.Full{},
   P.Partial{}, P.Full{}, P.Reuse{}]

def collect(runs: List<&2, P.Run>, +label: String) -> List<&2, M.Sample>:
  match runs:
    case Nil{}:
      []
    case P.Run{mode, ms, rows} <> rest:
      kept = Bool.pick(List<&2, M.Sample>, String.eq(P.name(mode), label), rows, [])
      List.append(&2, M.Sample, kept, collect(rest, label))

def count(rows: List<&2, M.Sample>) -> U32:
  U32.from_nat(List.length(&2, M.Sample, rows))

def in_band(s: M.Sample, low: U32, high: U32) -> Bool:
  +ms = M.total(s)
  ((ms >= low) && (ms <= high) : U32)

def pooled(+label: String, runs: List<&2, P.Run>) -> IO(Unit):
  +rows = collect(runs, label)
  +n = count(rows)
  short = List.filter(~M.Sample, ~(s => in_band(s, 7, 10)), rows)
  normal = List.filter(~M.Sample, ~(s => in_band(s, 15, 18)), rows)
  +long = List.filter(~M.Sample, ~(s => U32.is_ge(M.total(s), 50)), rows)
  seconds = List.filter(~M.Sample, ~(s => U32.is_ge(M.presenting(s), 1000)), long)
  do IO<Unit>:
    C.assert(U32.is_eq(n, 720), "unbalanced schedule")
    IO.print("pooled=" ++ label ++ " frames=" ++ U32.show(n) ++ " 7-10ms=" ++ U32.show(count(short))
      ++ " 15-18ms=" ++ U32.show(count(normal)) ++ " ge50_ms_sum=" ++ U32.show(M.wall(long))
      ++ " present_ge1000=" ++ U32.show(count(seconds)))
    M.summary(rows)

def finish(+runs: List<&2, P.Run>) -> IO(Unit):
  do IO<Unit>:
    P.reports(runs)
    pooled("full", runs)
    pooled("partial", runs)
    pooled("reuse", runs)

def usage() -> IO(Unit):
  IO.die(Unit, 2, "Usage: suite 1|2 [reverse]")

def scale(one: Bool, two: Bool, modes: List<&2, P.Mode>) -> IO(Unit):
  match one two:
    case True{} _:
      P.run(1, modes, runs => finish(runs))
    case _ True{}:
      P.run(2, modes, runs => finish(runs))
    case _ _:
      usage()

def reverse(ok: Bool, +flag: String) -> IO(Unit):
  match ok:
    case False{}:
      usage()
    case True{}:
      scale(String.eq(flag, "1"), String.eq(flag, "2"), List.reverse(&2, P.Mode, schedule()))

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> +flag <> Nil{}:
      scale(String.eq(flag, "1"), String.eq(flag, "2"), schedule())
    case _ <> flag <> order <> Nil{}:
      reverse(String.eq(order, "reverse"), flag)
    case _:
      usage()

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
