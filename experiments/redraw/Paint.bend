import Base
import ./Scene.bend as S

# Keep four equal pixels in one leaf. The window reads a power-of-two
# square whose visible rectangle starts at the top left.
def pack(flat: Bool, a: U32, b: U32, c: U32, d: U32) -> Image:
  match flat:
    case True{}:
      Pix{a}
    case False{}:
      Qua{Pix{a}, Pix{b}, Pix{c}, Pix{d}}

def block(+a: U32, +b: U32, +c: U32, +d: U32) -> Image:
  pack(U32.is_eq(a, b) && U32.is_eq(a, c) && U32.is_eq(a, d), a, b, c, d)

def inside(v: S.View, x: U32, y: U32) -> Bool:
  S.View{w, h, u, p} = v
  ((x < w) && (y < h) : U32)

def raster(+k: Nat, live: Bool, +v: S.View, +x: U32, +y: U32) -> Image:
  match k live:
    case _ False{}:
      Pix{0}
    case 0n True{}:
      Pix{S.pixel(v, x, y)}
    case 1n True{}:
      +xx = (x + 1 : U32)
      +yy = (y + 1 : U32)
      block(S.pixel(v, x, y), S.pixel(v, xx, y), S.pixel(v, x, yy), S.pixel(v, xx, yy))
    case 1n+e True{}:
      +h = U32.shln(1, e)
      +xx = (x + h : U32)
      +yy = (y + h : U32)
      a b c d = raster(e, True{}, v, x, y) raster(e, inside(v, xx, y), v, xx, y)
        raster(e, inside(v, x, yy), v, x, yy) raster(e, inside(v, xx, yy), v, xx, yy)
      Qua{a, b, c, d}

def full(+v: S.View) -> Image:
  raster(S.depth(v), True{}, v, 0, 0)
