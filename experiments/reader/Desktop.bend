import Base
import ./Article.bend as A
import ./Flow.bend as L
import ./Paint.bend as P
import ./Input.bend as I

type Book is Data:
  Book{blocks: List<&2, A.Block>, fonts: L.Fonts}

def resources(+path: String) -> String:
  +suffix : String = "/Contents/MacOS/Reader"
  Bool.pick(String, String.ends_with(path, suffix),
    String.take(path, Nat.sub(String.length(path), String.length(suffix))) ++ "/Contents/Resources/", "")

def load(+dir: String) -> IO(Book):
  +local = String.is_empty(dir)
  do IO<Book>:
    bs : List<&2, A.Block> <- A.read(Bool.pick(String, local, "experiments/reader/article.html", dir ++ "article.html"))
    fs : L.Fonts <- L.available(Bool.pick(String, local, "build/reader/", dir),
      Bool.pick(String, local, "../UniiBots/native/window/fonts/", dir))
    return Book{bs, fs}

def layout(book: Book, +w: U32, +u: U32) -> P.Sheet:
  Book{blocks, fs} = book
  P.fresh(L.page(blocks, fs, (w / u : U32)), w, u)

def fits(s: P.Sheet, width: U32, scale: U32) -> Bool:
  P.Sheet{p, w, u, entries} = s
  U32.is_eq(width, w) && U32.is_eq(scale, u)

def resized(same: Bool, s: P.Sheet, book: Book, w: U32, u: U32) -> P.Sheet:
  match same:
    case True{}:
      s
    case False{}:
      layout(book, w, u)

def limit(s: P.Sheet, h: U32) -> F32:
  P.Sheet{page, w, u, entries} = s
  U32.to_f32(L.bottom(page, (h / u : U32)))

def title(cache: Bool) -> String:
  "Bend Browser   /   Leitura    ·    " ++ Bool.pick(String, cache, "Com cache", "Sem cache")
    ++ "    ·    C para alternar"

def rename(change: Bool, win: Window, m: Bool) -> IO(Window):
  match change:
    case False{}:
      IO.pure(Window, win)
    case True{}:
      Window.set_title(win, title(m))

def update(idle: Bool, s: P.Sheet, old: Image, m: Bool, h: U32, y: U32) -> IO(P.Frame):
  match idle:
    case True{}:
      do IO<P.Frame>:
        IO.sleep(16)
        return P.Frame{s, y, old}
    case False{}:
      IO.pure(P.Frame, P.draw(s, m, h, y))

def events(pair: Window & Image & List<Event>, i: I.Input, +u: U32, +h: U32,
  +s: P.Sheet, y: U32, mode: Bool, k: Window -> P.Frame -> Bool -> I.Input -> IO(Unit)) -> IO(Unit):
  (win, image, xs) = pair
  next = I.apply(xs, i, U32.to_f32(u), U32.to_f32((h / u : U32)), limit(s, h))
  k(win, P.Frame{s, y, image}, mode, next)

def show(f: P.Frame, win: Window, input: I.Input, u: U32, h: U32, mode: Bool,
  k: Window -> P.Frame -> Bool -> I.Input -> IO(Unit)) -> IO(Unit):
  P.Frame{sheet, offset, image} = f
  do IO<Unit>:
    pair : Window & Image & List<Event> <- Window.frame(win, image)
    events(pair, input, u, h, sheet, offset, mode, k)

def present(pair: Window & U32 & U32, book: Book, +u: U32, last: P.Frame, prev_h: U32, prev_m: Bool,
  input: I.Input, k: Window -> P.Frame -> U32 -> Bool -> I.Input -> IO(Unit)) -> IO(Unit):
  (win, +w, h) = pair
  P.Frame{+old, last_y, image} = last
  I.Input{pos, +mode, quit} = input
  +height = U32.max(1, h)
  +same = fits(old, w, u)
  +changed = Bool.not(U32.is_eq(Bool.to_u32(mode), Bool.to_u32(prev_m)))
  +sheet = resized(same, old, book, w, u)
  +i = I.clamp(I.Input{pos, mode, quit}, limit(sheet, height))
  +y = I.at(i)
  idle = same && U32.is_eq(height, prev_h) && U32.is_eq(y, last_y) && Bool.not(changed)
  do IO<Unit>:
    handle : Window <- rename(changed, win, mode)
    f : P.Frame <- update(idle, sheet, image, mode, height, y)
    show(f, handle, i, u, height, mode, window => out => m => state => k(window, out, height, m, state))

def loop(n: Nat, win: Window, +book: Book, +u: U32, prev: P.Frame, h: U32, mode: Bool, i: I.Input) -> IO(Unit):
  match n i:
    case 0n _:
      Window.close(win)
    case _ I.Input{y, m, True{}}:
      Window.close(win)
    case 1n+rest state:
      do IO<Unit>:
        size : Window & U32 & U32 <- Window.size(win)
        present(size, book, u, prev, h, mode, state, w => out => height => flag => next =>
          loop(rest, w, book, u, out, height, flag, next))

def initial(scale: U32) -> I.Input:
  I.Input{0.0, U32.is_eq(scale, 2), False{}}

def start(pair: Window & U32, +book: Book, n: Nat, titled: Bool) -> IO(Unit):
  (win, +u) = pair
  sheet = layout(book, (800 * u : U32), u)
  loop(n, win, book, u, P.Frame{sheet, 0, Pix{0}}, 0, titled, initial(u))

def run(path: String, +native: Bool, n: Nat) -> IO(Unit):
  do IO<Unit>:
    book : Book <- load(resources(path))
    window : Window <- IO.try(Window, Window.open(title(native), 800, 560))
    win : Window <- Window.limits(window, 360, 240, 1440, 960)
    pair : Window & U32 <- Window.scale(win, native)
    start(pair, book, n, native)
