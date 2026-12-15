# A static cover with no frames submitted during the hold.
import Base
import ./Cover.bend as C

def change(frame: Window & Image & List<Event>, wait: U32,
  k: Window -> Bool -> IO(Unit)) -> IO(Unit):
  (win, im, xs) = frame
  do IO<Unit>:
    IO.sleep(wait)
    k(win, C.stopped(xs))

def show(win: Window, +w: U32, wait: U32, k: Window -> Bool -> IO(Unit)) -> IO(Unit):
  do IO<Unit>:
    w1 : Window <- Window.limits(win, w, 560, w, 560)
    frame : Window & Image & List<Event> <- Window.frame(w1, Pix{1582904})
    change(frame, wait, k)

def cycle(n: Nat, win: Window, close: Bool) -> IO(Unit):
  match n close:
    case 1n+m False{}:
      show(win, 690, 425, half => first =>
        show(half, 860, 1310, wide => second => cycle(m, wide, first || second)))
    case _ _:
      Window.close(win)

def main() -> IO(Unit):
  do IO<Unit>:
    win : Window <- IO.try(Window, Window.open("Bend   /   Stationary cover", 860, 560))
    cycle(4n, win, False{})
