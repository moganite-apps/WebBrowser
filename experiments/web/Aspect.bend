# The slot is the CSS padding box. Compute one transform per decode,
# after the natural dimensions are known. Never allocate its scaled area.
import Base
import ./Photo.bend as T

type Rect is Data:
  Rect{left: F32, top: F32, width: F32, height: F32}

# Position percentages refer to signed spare space. Negative positions
# use the same 7,000,000 tag as the layout protocol.
def offset(+code: U32, em: U32, space: F32) -> F32:
  +n = (code % 7000000 : U32)
  +v = U32.to_f32((n % 1000000 : U32))
  +unit = (n / 1000000 : U32)
  scale = Bool.pick(F32,U32.is_eq(unit,1),U32.to_f32(em),Bool.pick(F32,U32.is_eq(unit,2),16.0,1.0))
  d = Bool.pick(F32,U32.is_eq(unit,3),(space * (v / 10000.0) : F32),(v * scale / 100.0 : F32))
  (d * Bool.pick(F32,(code >= 7000000 : U32),(0.0 - 1.0 : F32),1.0) : F32)

def extent(raster: Bool, +v: F32) -> F32:
  Bool.pick(F32,raster,F32.max(1.0,F32.round(v)),v)

def place(key: T.Asset, +iw: F32, +ih: F32, +raster: Bool) -> Rect:
  match key:
    case T.Asset{url,w,h,bg}: Rect{0.0,0.0,U32.to_f32(w),U32.to_f32(h)}
    case T.Fitted{url,w,h,bg,cover,x,y,+em}:
      +a = U32.to_f32(w)
      +b = U32.to_f32(h)
      +sx = (a / F32.max(iw,0.001) : F32)
      +sy = (b / F32.max(ih,0.001) : F32)
      # Set the limiting axis exactly, avoiding a thin seam at 100%.
      +by_width = Bool.pick(Bool,cover,(sx >= sy : F32),(sx <= sy : F32))
      +dw = Bool.pick(F32,by_width,a,extent(raster,(iw * sy : F32)))
      +dh = Bool.pick(F32,by_width,extent(raster,(ih * sx : F32)),b)
      Rect{offset(x,em,(a - dw : F32)),offset(y,em,(b - dh : F32)),dw,dh}
