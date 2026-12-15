# A second application covers the centered 800 x 500 test window.
# Leave both processes independent so the first one also loses focus.
import Base

def stopped(events: List<Event>) -> Bool:
  match events:
    case Nil{}:
      False{}
    case Close{} <> rest:
      True{}
    case Key{27, True{}} <> rest:
      True{}
    case _ <> rest:
      stopped(rest)

def step(frame: Window & Image & List<Event>, elapsed: Nat,
  done: Bool -> Window -> Image -> IO(Unit)) -> IO(Unit):
  (win, image, events) = frame
  done(stopped(events) || Nat.is_ge(elapsed, 1500n), win, image)

def loop(fuel: Nat, stop: Bool, +start: Nat, win: Window, image: Image) -> IO(Unit):
  match fuel stop:
    case 0n _:
      Window.close(win)
    case _ True{}:
      Window.close(win)
    case 1n+n False{}:
      do IO<Unit>:
        frame : Window & Image & List<Event> <- Window.frame(win, image)
        now : Nat <- IO.now()
        IO.sleep(16)
        step(frame, Nat.sub(now, start), quit => w => out => loop(n, quit, start, w, out))

def main() -> IO(Unit):
  do IO<Unit>:
    win : Window <- IO.try(Window, Window.open("Bend   /   Visibility check   ·   Esc to close", 860, 560))
    start : Nat <- IO.now()
    loop(120n, False{}, start, win, Pix{1582904})
