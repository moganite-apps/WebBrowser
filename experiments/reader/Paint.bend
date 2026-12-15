# Each entry contains the glyph coverage for one line at a local origin.
# A sheet owns exactly one layout and scale. Reflow starts with no entries.
import Base
import ./Flow.bend as L
import ../../../UniiBots/native/window/Font.bend as F
import ../../../UniiBots/native/window/Text.bend as T
import ../../../UniiBots/native/window/Draw.bend as D

type Run is Data:
  Run{y: U32, ink: D.Prims}

type Sheet is Data:
  Sheet{page: L.Page, width: U32, scale: U32, kept: List<&2, Run>}

def fresh(page: L.Page, w: U32, u: U32) -> Sheet:
  Sheet{page, w, u, []}

def glyphs(st: L.Style, s: String, +u: F32) -> D.Prims:
  L.Style{face, +size, h, gap, r, g, b} = st
  F.Face{+asc, desc, gs} = face
  base = F32.round((((U32.to_f32(h) - (asc + desc) * size) * 0.5 + asc * size) * u : F32))
  T.Text.run(s, gs, (size * u : F32), 0.0, base, r, g, b, 1.0, 1000000.0, 1.0, D.PNil{})

def find(old: List<&2, Run>, +y: U32) -> Maybe<&2, D.Prims>:
  match old:
    case Nil{}:
      None{}
    case Run{top, ink} <> rest:
      Bool.pick(Maybe<&2, D.Prims>, U32.is_eq(top, y), Some{ink}, find(rest, y))

def resolve(hit: Maybe<&2, D.Prims>, st: L.Style, s: String, u: U32) -> D.Prims:
  match hit:
    case Some{ink}:
      ink
    case None{}:
      glyphs(st, s, U32.to_f32(u))

def visible(take: Bool, +y: U32, st: L.Style, s: String, u: U32, old: List<&2, Run>) -> List<&2, Run>:
  match take:
    case True{}:
      [Run{y, resolve(find(old, y), st, s, u)}]
    case False{}:
      []

def prepare(rows: List<&2, L.Line>, +top: U32, +bottom: U32, +u: U32,
  +old: List<&2, Run>) -> List<&2, Run>:
  match rows:
    case Nil{}:
      []
    case L.Line{+y, +st, s} <> tail:
      hit = ((y < bottom) && (y + L.height(st) > top) : U32)
      line rest = visible(hit, y, st, s, u, old)
        prepare(tail, top, bottom, u, old)
      List.append(&2, Run, line, rest)

def place(lines: List<&2, Run>, +x: U32, +top: U32, +u: U32, +w: U32, +h: U32,
  paper: D.Prims) -> D.Prims:
  match lines:
    case Nil{}:
      paper
    case Run{y, ink} <> rest:
      # PBlk coordinates have a 1024 px bias, including for partially clipped lines.
      dy = (1024 + y * u - top * u : U32)
      D.Prims.move(ink, 0.0, 0.0, (1024 + x * u : U32), dy, 1.0, 1024, 1024,
        (1024 + w : U32), (1024 + h : U32), place(rest, x, top, u, w, h, paper))

def paper(+w: U32, +h: U32, +u: U32, top: U32, len: U32) -> D.Prims:
  +width = U32.to_f32(w)
  prog = (width * U32.to_f32((top * u + h : U32)) / U32.to_f32((len * u : U32)) : F32)
  D.PBox{0.0, 0.0, F32.min(width, prog), (3.0 * U32.to_f32(u) : F32), 0.0, 0.0, 0.44, 0.39, 1.0,
    D.PBox{0.0, 0.0, width, U32.to_f32(h), 0.0, 0.986, 0.982, 0.962, 1.0, D.PNil{}}}

def pixels(pair: Image & D.Cells) -> Image:
  (image, bins) = pair
  image

def depth(+w: U32, h: U32) -> Nat:
  Nat.sub(1n+U32.log2((U32.max(w, h) - 1 : U32)), 6n)

def render(+k: Nat, ps: D.Prims, w: U32, h: U32) -> Image:
  bins = D.Bin.build(k, False{}, False{}, 0, ps, 0, 0, w, h)
  pixels(D.Frame.full(bins, k, Pix{0}))

type Frame is Data:
  Frame{sheet: Sheet, offset: U32, image: Image}

def draw(sheet: Sheet, +keep: Bool, +h: U32, scroll: U32) -> Frame:
  Sheet{+page, +w, +u, old} = sheet
  L.Page{x, len, rows} = page
  +top = U32.min(scroll, L.bottom(page, (h / u : U32)))
  +runs = prepare(rows, top, (top + (h + u - 1) / u : U32), u, Bool.pick(List<&2, Run>, keep, old, []))
  ps = place(runs, x, top, u, w, h, paper(w, h, u, top, len))
  Frame{Sheet{page, w, u, Bool.pick(List<&2, Run>, keep, runs, [])}, top,
    render(depth(w, h), ps, w, h)}
