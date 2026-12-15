# Layout is in logical points. Only rasterization depends on display scale.
import Base
import ./Article.bend as A
import ./FontPack.bend as K
import ../../../UniiBots/native/window/Font.bend as F
import ../../../UniiBots/native/window/Text.bend as T

type Fonts is Data:
  Fonts{regular: F.Face, bold: F.Face}

def load_fonts(+dir: String) -> IO(Fonts):
  do IO<Fonts>:
    normal : F.Face <- F.Face.load(dir ++ "Inter-Regular.ttf")
    bold : F.Face <- F.Face.load(dir ++ "Inter-SemiBold.ttf")
    return Fonts{normal, bold}

def fonts() -> IO(Fonts):
  load_fonts("../UniiBots/native/window/fonts/")

def prepared(+dir: String) -> IO(Fonts):
  do IO<Fonts>:
    normal : F.Face <- K.require(dir ++ "Inter-Regular.bbf", 0)
    bold : F.Face <- K.require(dir ++ "Inter-SemiBold.bbf", 1)
    return Fonts{normal, bold}

def available(+packs: String, +sources: String) -> IO(Fonts):
  do IO<Fonts>:
    normal : F.Face <- K.load(packs ++ "Inter-Regular.bbf", sources ++ "Inter-Regular.ttf", 0)
    bold : F.Face <- K.load(packs ++ "Inter-SemiBold.bbf", sources ++ "Inter-SemiBold.ttf", 1)
    return Fonts{normal, bold}

# Independent font files. Join before measuring or drawing any text.
def parallel_fonts(+dir: String) -> IO(Fonts):
  do IO<Fonts>:
    pending : Chan(F.Face) <- IO.fork(F.Face, F.Face.load(dir ++ "Inter-Regular.ttf"))
    bold : F.Face <- F.Face.load(dir ++ "Inter-SemiBold.ttf")
    normal : F.Face <- IO.join(F.Face, pending)
    return Fonts{normal, bold}

type Style is Data:
  Style{face: F.Face, size: F32, height: U32, before: U32, red: F32, green: F32, blue: F32}

def style(fs: Fonts, r: A.Role, width: U32) -> Style:
  Fonts{regular, bold} = fs
  match r:
    case A.Label{}:
      Style{bold, 12.0, 20, 16, 0.0, 0.40, 0.36}
    case A.Title{}:
      Style{bold, Bool.pick(F32, (width < 480 : U32), 32.0, 44.0), 56, 10, 0.08, 0.16, 0.20}
    case A.Heading{}:
      Style{bold, 25.0, 34, 28, 0.08, 0.16, 0.20}
    case A.Quote{}:
      Style{bold, 23.0, 34, 24, 0.0, 0.40, 0.36}
    case A.Body{}:
      Style{regular, 18.0, 29, 15, 0.16, 0.22, 0.25}

def height(s: Style) -> U32:
  Style{face, size, h, before, r, g, b} = s
  h

def measure(st: Style, s: String) -> F32:
  Style{face, size, h, gap, r, g, b} = st
  F.Face{asc, desc, gs} = face
  T.Text.width(s, gs, size, 0.0)

type Line is Data:
  Line{y: U32, style: Style, text: String}

type Page is Data:
  Page{x: U32, height: U32, lines: List<&2, Line>}

type Pen is Data:
  Pen{top: U32, rev: List<&2, Line>}

def put(p: Pen, +st: Style, words: List<&2, String>) -> Pen:
  Pen{+y, rows} = p
  Pen{(y + height(st) : U32), Line{y, st, String.join(List.reverse(&2, String, words), " ")} <> rows}

def spaced(p: Pen, s: Style) -> Pen:
  Pen{y, rows} = p
  Style{face, size, h, gap, r, g, b} = s
  Pen{(y + gap : U32), rows}

def words(xs: List<&2, String>, +st: Style, +limit: F32, +space: F32,
  +cur: List<&2, String>, +used: F32, +p: Pen) -> Pen:
  match xs:
    case Nil{}:
      put(p, st, cur)
    case +w <> tail:
      +width = measure(st, w)
      +end = (used + width : F32)
      +wrap = ((used > 0.0) && (end > limit) : F32)
      words(tail, st, limit, space,
        w <> Bool.pick(List<&2, String>, wrap, [], cur),
        (Bool.pick(F32, wrap, width, end) + space : F32),
        Bool.pick(Pen, wrap, put(p, st, cur), p))

def nonempty(w: String) -> Bool:
  Bool.not(String.is_empty(w))

def layout(xs: List<&2, A.Block>, +fs: Fonts, +w: U32, +col: U32, p: Pen) -> Page:
  match xs p:
    case Nil{} Pen{y, rows}:
      Page{((w - col) / 2 : U32), (y + 52 : U32), List.reverse(&2, Line, rows)}
    case A.Block{role, s} <> tail pen:
      +st = style(fs, role, w)
      parts = List.filter(~String, ~nonempty, String.split(s, ' '))
      layout(tail, fs, w, col, words(parts, st, U32.to_f32(col), measure(st, " "), [], 0.0, spaced(pen, st)))

def page(xs: List<&2, A.Block>, fs: Fonts, +width: U32) -> Page:
  margin = Bool.pick(U32, (width < 480 : U32), 20, 40)
  layout(xs, fs, width, U32.min(620, (width - U32.min(width, (margin * 2 : U32)) : U32)), Pen{26, []})

def bottom(p: Page, +h: U32) -> U32:
  Page{x, len, lines} = p
  (U32.max(len, h) - h : U32)
