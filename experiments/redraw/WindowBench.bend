# The same trace with Window.size, native submission and event processing.
# Don't silently record a different scale or a user resize under a known label.
import Base
import ./Trace.bend as T
import ./Scene.bend as S
import ./Paint.bend as P
import ./Desktop.bend as D
import ./Bench.bend as B

def guard(ok: Bool, w: Window, go: Window -> IO(Unit)) -> IO(Unit):
  match ok:
    case True{}:
      go(w)
    case False{}:
      do IO<Unit>:
        Window.close(w)
        IO.die(Unit, 1, "Benchmark stopped. Check the window size and display scale.")

def live(i: D.Input) -> Bool:
  D.Input{p, drag, part, quit} = i
  Bool.not(quit)

def play(xs: List<&2, U32>, win: Window, im: Image, prev: S.View, +part: Bool, +u: U32,
  done: Window -> Image -> IO(Unit)) -> IO(Unit):
  match xs:
    case Nil{}:
      done(win, im)
    case p <> rest:
      do IO<Unit>:
        sized : Window & U32 & U32 <- Window.size(win)
        D.present(sized, u, D.Input{p, False{}, part, False{}}, im, prev, part,
          w => out => +v => mode => ctrl => guard(live(ctrl) && P.same_size(v, T.first(u)), w,
            handle => play(rest, handle, out, v, part, u, done)))

def batches(n: Nat, w: Window, im: Image, +part: Bool, +u: U32, ms: Nat, count: U32) -> IO(Unit):
  match n:
    case 0n:
      do IO<Unit>:
        Window.close(w)
        B.finish(ms, count, im)
    case 1n+m:
      do IO<Unit>:
        t0 : Nat <- IO.now()
        play(T.path(), w, im, T.first(u), part, u, win => out => do IO<Unit>:
          t1 : Nat <- IO.now()
          +dt : Nat = Nat.sub(t1, t0)
          IO.print("batch_ms=" ++ Nat.show(dt))
          batches(m, win, out, part, u, Nat.add(ms, dt),
            (count + U32.from_nat(List.length(&2, U32, T.path())) : U32)))

def ready(pair: Window & U32, +part: Bool, wanted: U32) -> IO(Unit):
  (window, +u) = pair
  guard(U32.is_eq(u, wanted), window, w => do IO<Unit>:
    threads : U32 <- IO.thread_count()
    IO.print("partial=" ++ Bool.show(part) ++ " scale=" ++ U32.show(u) ++ " threads=" ++ U32.show(threads))
    first : Image <- IO.pure(Image, P.full(T.first(u)))
    play(T.path(), w, first, T.first(u), part, u, win => im => batches(5n, win, im, part, u, 0n, 0)))

def run(part: Bool, +u: U32) -> IO(Unit):
  do IO<Unit>:
    w : Window <- D.open()
    win : Window <- Window.set_title(w, "Bend Browser    /    Frame timing    ·    Esc to stop")
    info : Window & U32 <- Window.scale(win, U32.is_eq(u, 2))
    ready(info, part, u)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    B.parse(args, part => u => run(part, u))
