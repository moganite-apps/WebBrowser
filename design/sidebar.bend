# Visual reference only. Run `bend sidebar.bend` from this directory.
# Sources used for the checked-in image: UniiBots 09255d0 and Bend 4b23f675.
# The examples use original sample icons. The two columns are 256 pt each at 2x.
import Base
import ../../UniiBots/native/window/Web.bend as W
import ../../UniiBots/native/window/Font.bend as F
import ../../UniiBots/native/window/Tokens.bend as K
import ../../UniiBots/native/window/Estilo.bend as E
import ../../UniiBots/native/window/Layout.bend as L
import ../../UniiBots/native/window/Draw.bend as D
import ../../UniiBots/native/window/Png.bend as P
import ../../UniiBots/native/window/Text.bend as T

def at(x: F32, y: F32, kid: W.Node, rest: W.Node) -> W.Node:
  W.NAt{x, y, kid, rest}

def stack(a: W.Node, b: W.Node) -> W.Node:
  at(0.0, 0.0, a, b)

def square(+w: F32, r: F32, c: W.Col) -> W.Node:
  W.NBox{w, w, r, c}

def badge(c: U32, strokes: T.Strokes) -> W.Node:
  stack(square(24.0, E.E.r_botao(), K.Col.of(c, 1.0)),
    at(3.0, 3.0, W.NIco{strokes, 18.0, K.Col.of(16777215, 1.0)}, W.NNil{}))

def book() -> W.Node:
  badge(3763029, T.KRing{4.0, 3.0, 16.0, 18.0, 2.5,
    T.KLine{8.0, 3.5, 8.0, 20.5, T.KLine{12.0, 8.0, 16.0, 8.0, T.KNil{}}}})

def grid() -> W.Node:
  badge(6772405, T.KRing{3.0, 4.0, 18.0, 16.0, 2.5,
    T.KLine{10.0, 4.0, 10.0, 20.0, T.KLine{10.0, 11.0, 21.0, 11.0, T.KNil{}}}})

def shapes() -> W.Node:
  badge(12211252, T.KRing{3.0, 3.0, 12.0, 12.0, 6.0,
    T.KRing{9.0, 9.0, 12.0, 12.0, 6.0, T.KNil{}}})

def loupe(d: Bool) -> W.Node:
  W.NIco{T.KRing{3.0, 3.0, 14.0, 14.0, 7.0, T.KLine{15.0, 15.0, 21.0, 21.0, T.KNil{}}},
    E.E.ico(), K.K.dim(d)}

def close(d: Bool) -> W.Node:
  W.NIco{T.KLine{6.0, 6.0, 18.0, 18.0, T.KLine{6.0, 18.0, 18.0, 6.0, T.KNil{}}},
    E.E.ico(), K.K.text(d)}

def back(+d: Bool, s: U32) -> W.Node:
  match s:
    case 0:
      W.NNil{}
    case 1:
      W.NBox{E.E.bw(), E.E.ah(), E.E.r_linha(), K.K.hot(d)}
    case _:
      at(0.0, E.E.ss_y(), W.NShd{E.E.bw(), E.E.ah(), E.E.r_linha(), E.E.ss_s(), K.K.selshd(d)},
        W.NBox{E.E.bw(), E.E.ah(), E.E.r_linha(), K.K.sel(d)})

def row(+d: Bool, s: U32, icon: W.Node, name: String, sub: String, tail: W.Node) -> W.Node:
  +top = ((E.E.ah() - E.E.rtx()) * 0.5 : F32)
  stack(back(d, s),
    at(E.E.ain(), 10.0, icon,
    at(E.E.atx(), top, W.NTxt{E.E.tf_linha_nome(), E.E.ts_linha_nome(), E.E.tl_linha_nome(), K.K.text(d), 0.0, name},
    at(E.E.atx(), (top + E.E.tl_linha_nome() + 1.0 : F32),
      W.NTxt{E.E.tf_linha_sub(), E.E.ts_linha_sub(), E.E.tl_linha_sub(), K.K.sub(d), 0.0, sub},
    at(208.0, 14.0, tail, W.NNil{})))))

def field(+d: Bool) -> W.Node:
  stack(W.NBox{E.E.bw(), E.E.busca(), E.E.r_linha(), K.K.field(d)},
    at(12.0, 10.0, loupe(d),
    at(36.0, ((E.E.busca() - E.E.tl_busca()) * 0.5 : F32),
      W.NTxt{E.E.tf_busca(), E.E.ts_busca(), E.E.tl_busca(), K.K.dim(d), 0.0, "Search tabs"}, W.NNil{})))

def head(+d: Bool, label: String) -> W.Node:
  at(18.0, 12.0, W.NTxt{E.E.tf_secao(), E.E.ts_secao(), E.E.tl_secao(), K.K.text(d), 0.0, label},
    at(198.0, 16.0, square(10.0, 5.0, K.K.sub(d)),
    at(214.0, 16.0, square(10.0, 5.0, K.K.dim(d)),
    at(230.0, 16.0, square(10.0, 5.0, K.K.text(d)), W.NNil{}))))

def half(+d: Bool, label: String) -> W.Node:
  +x = E.E.bx()
  +y : F32 = 88.0
  stack(W.NGrd{E.E.lat(), 240.0, K.K.bg0(d), K.K.bg1(d)},
    stack(head(d, label),
    at(x, 40.0, field(d),
    at(x, y, row(d, 0, book(), "Bend guide", "Resting", W.NNil{}),
    at(x, (y + E.E.aslot() : F32), row(d, 1, grid(), "Layout tests", "Hover", close(d)),
    at(x, (y + 2.0 * E.E.aslot() : F32), row(d, 2, shapes(), "Design tokens", "Selected", W.NNil{}), W.NNil{}))))))

def sheet() -> W.Node:
  stack(half(False{}, "Light theme"), at(E.E.lat(), 0.0, half(True{}, "Dark theme"), W.NNil{}))

def save(frame: Image & D.Cells) -> IO(Unit):
  (image, rest) = frame
  P.Png.save("sidebar.png", image, 1024, 1024, 480)

def paint(fs: W.Fonts) -> IO(Unit):
  ps = L.Flat.go(sheet(), 0.0, 0.0, 2.0, fs, 0.0, 0.0, 1024.0, 480.0, 0.0, 0.0,
    L.Flat.wide(), L.Flat.wide(), 0.0, 1.0, 1.0, 1.0, 1.0, D.PNil{})
  bins = D.Bin.build(4n, False{}, False{}, 0, ps, 0, 0, 1024, 480)
  save(D.Frame.full(bins, 4n, Pix{0}))

def main() -> IO(Unit):
  do IO<Unit>:
    reg : F.Face <- F.Face.load("../../UniiBots/native/window/fonts/Inter-Regular.ttf")
    med : F.Face <- F.Face.load("../../UniiBots/native/window/fonts/Inter-Medium.ttf")
    sem : F.Face <- F.Face.load("../../UniiBots/native/window/fonts/Inter-SemiBold.ttf")
    paint(W.Fonts{reg, med, sem})
