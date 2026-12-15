# One mode and one scale per process so peak RSS belongs to just that run.
# IO.now has millisecond resolution. Time a whole trace, then divide.
import Base
import ./Scene.bend as S
import ./Paint.bend as P
import ./Trace.bend as T

def play(xs: List<&2, U32>, +part: Bool, +u: U32, prev: S.View, im: Image) -> Image:
  match xs:
    case Nil{}:
      im
    case p <> rest:
      +v = T.base(u, p)
      play(rest, part, u, v, P.step(part, im, prev, v))

# Consume the last image outside the timed part. A cheap representation
# counter also distinguishes live image content from the process high water.
def leaves(im: Image) -> U32:
  match im:
    case Pix{c}:
      1
    case Qua{a, b, c, d}:
      (leaves(a) + leaves(b) + leaves(c) + leaves(d) : U32)

def finish(+ms: Nat, +frames: U32, last: Image) -> IO(Unit):
  IO.print("frames=" ++ U32.show(frames) ++ " elapsed_ms=" ++ Nat.show(ms) ++
    " mean_ms=" ++ F32.show((U32.to_f32(U32.from_nat(ms)) / U32.to_f32(frames) : F32)) ++
    " last_image_leaves=" ++ U32.show(leaves(last)))

def measure(n: Nat, +part: Bool, +u: U32, im: Image, ms: Nat, count: U32) -> IO(Unit):
  match n:
    case 0n:
      finish(ms, count, im)
    case 1n+m:
      do IO<Unit>:
        t0 : Nat <- IO.now()
        next : Image <- IO.pure(Image, play(T.path(), part, u, T.first(u), im))
        t1 : Nat <- IO.now()
        +dt : Nat = Nat.sub(t1, t0)
        IO.print("batch_ms=" ++ Nat.show(dt))
        measure(m, part, u, next, Nat.add(ms, dt),
          (count + U32.from_nat(List.length(&2, U32, T.path())) : U32))

def run(+part: Bool, +u: U32) -> IO(Unit):
  do IO<Unit>:
    threads : U32 <- IO.thread_count()
    IO.print("partial=" ++ Bool.show(part) ++ " scale=" ++ U32.show(u) ++ " threads=" ++ U32.show(threads))
    first : Image <- IO.pure(Image, P.full(T.first(u)))
    warm : Image <- IO.pure(Image, play(T.path(), part, u, T.first(u), first))
    measure(5n, part, u, warm, 0n, 0)

def usage() -> IO(Unit):
  IO.die(Unit, 2, "Usage: bench full|partial 1|2")

def choose(valid: Bool, part: Bool, two: Bool, start: Bool -> U32 -> IO(Unit)) -> IO(Unit):
  match valid:
    case True{}:
      start(part, S.pick(two, 2, 1))
    case False{}:
      usage()

def parse(args: List<String>, start: Bool -> U32 -> IO(Unit)) -> IO(Unit):
  match args:
    case _ <> +mode <> +scale <> Nil{}:
      +part = String.eq(mode, "partial")
      +two = String.eq(scale, "2")
      choose((part || String.eq(mode, "full")) && (two || String.eq(scale, "1")), part, two, start)
    case _:
      usage()

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    parse(args, part => u => run(part, u))
