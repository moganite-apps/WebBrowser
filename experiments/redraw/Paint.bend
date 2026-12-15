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

# Damage includes the previous and next disc and the two reflection columns.
# Bounds are in physical pixels. A nearest-point test handles the left edge
# without unsigned subtraction. A ripple extends at most 1.18 radii.
type Spot is Data:
  Spot{x: U32, y: U32}

type Damage is Data:
  Damage{before: Spot, after: Spot, radius: U32, water: U32}

def spot(v: S.View) -> Spot:
  S.View{w, h, u, +p} = v
  Spot{S.sun_x(w, p), S.sun_y(h, p)}

def damage(before: S.View, after: S.View) -> Damage:
  S.View{+w, +h, u, +p} = after
  Damage{spot(before), Spot{S.sun_x(w, p), S.sun_y(h, p)}, S.radius(w, h), S.horizon(h)}

def touches(s: Spot, +r: U32, water: U32, +x: U32, +y: U32, +size: U32) -> Bool:
  Spot{+cx, +cy} = s
  +dx = S.delta(cx, U32.clamp(cx, x, (x + size - 1 : U32)))
  dy = S.delta(cy, U32.clamp(cy, y, (y + size - 1 : U32)))
  (((dx < r) && (dy < r)) || ((y + size > water) && (dx * 100 < r * 118)) : U32)

def hits(d: Damage, +x: U32, +y: U32, +size: U32) -> Bool:
  Damage{a, b, +r, +water} = d
  touches(a, r, water, x, y, size) || touches(b, r, water, x, y, size)

# Descend only where the image may change. Stop at 16 px tiles to amortize
# the intersection tests. raster is shared with the independent full pass.
def patch(+k: Nat, hit: Bool, old: Image, +v: S.View, +d: Damage, +x: U32, +y: U32) -> Image:
  match k hit old:
    case _ False{} im:
      im
    case 4n True{} im:
      raster(4n, inside(v, x, y), v, x, y)
    case 1n+e True{} Qua{nw, ne, sw, se}:
      +s = U32.shln(1, e)
      +xx = (x + s : U32)
      +yy = (y + s : U32)
      a b c f = patch(e, hits(d, x, y, s), nw, v, d, x, y)
        patch(e, hits(d, xx, y, s), ne, v, d, xx, y)
        patch(e, hits(d, x, yy, s), sw, v, d, x, yy)
        patch(e, hits(d, xx, yy, s), se, v, d, xx, yy)
      Qua{a, b, c, f}
    case n True{} im:
      raster(n, inside(v, x, y), v, x, y)

def same_size(a: S.View, b: S.View) -> Bool:
  S.View{w, h, u, p} = a
  S.View{x, y, z, q} = b
  U32.is_eq(w, x) && U32.is_eq(h, y) && U32.is_eq(u, z)

def same_pos(a: S.View, b: S.View) -> Bool:
  S.View{w, h, u, p} = a
  S.View{x, y, z, q} = b
  U32.is_eq(p, q)

def redraw(reset: Bool, still: Bool, old: Image, prev: S.View, +next: S.View) -> Image:
  match reset still:
    case True{} _:
      full(next)
    case False{} True{}:
      old
    case False{} False{}:
      patch(S.depth(next), True{}, old, next, damage(prev, next), 0, 0)

def step(partial: Bool, old: Image, +prev: S.View, +next: S.View) -> Image:
  redraw(Bool.not(partial && same_size(prev, next)), same_pos(prev, next), old, prev, next)
