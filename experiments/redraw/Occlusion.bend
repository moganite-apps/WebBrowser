# Two processes. Keep focus on the front window while changing coverage.
# Both stop on their own. Classify each transition from AppKit notifications.
import Base
import ./Cover.bend as C
import ./Paint.bend as P
import ./Trace.bend as T
import ./Check.bend as Check

def unpack(pair: Window & Image & List<Event>,
  done: Window -> Image -> Bool -> IO(Unit)) -> IO(Unit):
  (win, image, events) = pair
  done(win, image, C.stopped(events))

def watch(fuel: Nat, stop: Bool, win: Window, im: Image, +start: Nat, count: U32, peak: U32) -> IO(Unit):
  match fuel stop:
    case 1n+n False{}:
      do IO<Unit>:
        t : Nat <- IO.now()
        frame : Window & Image & List<Event> <- Window.frame(win, im)
        +now : Nat <- IO.now()
        unpack(frame, w => out => quit =>
          watch(n, quit || Nat.is_ge(Nat.sub(now, start), 9000n), w, out, start,
            (count + 1 : U32), U32.max(peak, U32.from_nat(Nat.sub(now, t)))))
    case _ _:
      do IO<Unit>:
        Window.close(win)
        IO.print("frames=" ++ U32.show(count) ++ " max_ms=" ++ U32.show(peak))

def target(pair: Window & U32) -> IO(Unit):
  (win, +u) = pair
  do IO<Unit>:
    Check.assert(U32.is_eq(u, 2), "expected a 2x display")
    im : Image <- IO.pure(Image, P.full(T.first(u)))
    start : Nat <- IO.now()
    watch(5000n, False{}, win, im, start, 0, 0)

# The fixed top left stays 30 points above and to the left of the target.
# The smaller width exposes its right edge while the front app stays active.
def width(+elapsed: U32, cover: Bool) -> U32:
  Bool.pick(U32, cover && (elapsed % 1800 >= 450 : U32), 860, 690)

def fit(same: Bool, win: Window, +w: U32) -> IO(Window):
  match same:
    case True{}:
      IO.pure(Window, win)
    case False{}:
      Window.limits(win, w, 560, w, 560)

def front(fuel: Nat, stop: Bool, win: Window, +start: Nat, +cover: Bool, old: U32) -> IO(Unit):
  match fuel stop:
    case 1n+n False{}:
      do IO<Unit>:
        +now : Nat <- IO.now()
        +w : U32 <- IO.pure(U32, width(U32.from_nat(Nat.sub(now, start)), cover))
        sized : Window <- fit(U32.is_eq(old, w), win, w)
        frame : Window & Image & List<Event> <- Window.frame(sized, Pix{1582904})
        IO.sleep(20)
        unpack(frame, handle => im => quit =>
          front(n, quit || Nat.is_ge(Nat.sub(now, start), 7200n), handle, start, cover, w))
    case _ _:
      Window.close(win)

def run(back: Bool, cover: Bool, edge: Bool) -> IO(Unit):
  match back cover edge:
    case True{} _ _:
      do IO<Unit>:
        w : Window <- IO.try(Window, Window.open("Bend   /   Presentation trace", 800, 500))
        pair : Window & U32 <- Window.scale(w, True{})
        target(pair)
    case _ False{} False{}:
      IO.die(Unit, 2, "Usage: occlusion target|cover|edge")
    case _ cycle _:
      do IO<Unit>:
        w : Window <- IO.try(Window, Window.open("Bend   /   Visibility control   ·   Esc to close", 860, 560))
        now : Nat <- IO.now()
        front(400n, False{}, w, now, cycle, 860)

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> +s <> Nil{}:
      run(String.eq(s, "target"), String.eq(s, "cover"), String.eq(s, "edge"))
    case _:
      IO.die(Unit, 2, "Usage: occlusion target|cover|edge")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
