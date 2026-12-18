# A painted layer carries the winding shared by a square and just the
# edges that can still change it. A flat opaque layer hides everything below.
import Base
import ./SvgPath.bend as P
import ./Photo.bend as T

# A ramp stores a projection in device coordinates. Resolve its transform
# once per definition. Solid tiles retain the constant-color fast path.
type Ink is Data:
  Solid{rgb: U32}
  Ramp{start: U32, end: U32, x: F32, y: F32, dx: F32, dy: F32}
  Hidden{}

def byte(a: U32, b: U32, +t: F32) -> U32:
  l = U32.to_f32((a .&. 255 : U32))
  r = U32.to_f32((b .&. 255 : U32))
  F32.to_u32(F32.round((l * (1.0 - t) + r * t : F32)))

def shade(ink: Ink, x: F32, y: F32) -> U32:
  match ink:
    case Solid{v}: v
    case Ramp{+a,+b,l,t,u,v}:
      +k = F32.max(0.0,F32.min(1.0,((x - l) * u + (y - t) * v : F32)))
      r = byte((a >> 16n : U32),(b >> 16n : U32),k)
      g = byte((a >> 8n : U32),(b >> 8n : U32),k)
      (r * 65536 + g * 256 + byte(a,b,k) : U32)
    case _: 0

type Layer is Data:
  Layer{rgb: Ink, even: Bool, wind: U32, edges: List<&2,P.Edge>}

type Scene is Data:
  Scene{base: Ink, layers: List<&2,Layer>}

type Box is Data:
  Box{x: F32, y: F32, right: F32, bottom: F32}

def inside(even: Bool, +wind: U32) -> Bool:
  Bool.pick(Bool,even,U32.is_eq((wind .&. 1 : U32),1),Bool.not(U32.is_zero(wind)))

# A rightward ray uses a half-open y interval at a shared vertex.
def trim(xs: List<&2,P.Edge>, +box: Box, wind: U32, +out: List<&2,P.Edge>) -> U32 & List<&2,P.Edge>:
  match xs:
    case Nil{}: (wind,out)
    case P.Edge{+x,+y,+u,+v,+dir} <> tail:
      Box{l,+t,r,+b} = box
      +cross = ((y <= t) && (v >= b) && (F32.min(x,u) >= r) : F32)
      keep = Bool.not(cross) && ((y < b) && (v > t) && (F32.max(x,u) > l) : F32)
      more = Bool.pick(List<&2,P.Edge>,keep,P.Edge{x,y,u,v,dir} <> out,out)
      trim(tail,box,(wind + Bool.pick(U32,cross,dir,0) : U32),more)

def stack(test: U32 & List<&2,P.Edge>, +rgb: Ink, even: Bool, lower: Scene) -> Scene:
  match test lower:
    case Tuple{w,Nil{}} Scene{bg,layers}:
      Bool.pick(Scene,inside(even,w),Scene{rgb,[]},Scene{bg,layers})
    case Tuple{w,e <> es} Scene{bg,layers}:
      Scene{bg,Layer{rgb,even,w,e <> es} <> layers}

def clip(scene: Scene, +box: Box) -> Scene:
  match scene:
    case Scene{bg,Nil{}}: Scene{bg,[]}
    case Scene{bg,Layer{rgb,even,wind,es} <> tail}:
      stack(trim(es,box,wind,[]),rgb,even,clip(Scene{bg,tail},box))

def sample(es: List<&2,P.Edge>, +px: F32, +py: F32, wind: U32) -> U32:
  match es:
    case Nil{}: wind
    case P.Edge{+x,+y,u,+v,d} <> rest:
      hit = ((y <= py) && (py < v) && ((px - x) * (v - y) < (py - y) * (u - x)) : F32)
      sample(rest,px,py,(wind + Bool.pick(U32,hit,d,0) : U32))

def color(scene: Scene, +x: F32, +y: F32) -> U32:
  match scene:
    case Scene{bg,Nil{}}: shade(bg,x,y)
    case Scene{bg,Layer{rgb,even,wind,es} <> rest}:
      Bool.pick(U32,inside(even,sample(es,x,y,wind)),shade(rgb,x,y),color(Scene{bg,rest},x,y))

# Composite first at each sample, then average the four RGB triples.
def channel(a: U32, b: U32, c: U32, d: U32) -> U32:
  (((a .&. 255) + (b .&. 255) + (c .&. 255) + (d .&. 255) + 2) / 4 : U32)

def average(+a: U32, +b: U32, +c: U32, +d: U32) -> Image:
  r = channel((a >> 16n : U32),(b >> 16n : U32),(c >> 16n : U32),(d >> 16n : U32))
  g = channel((a >> 8n : U32),(b >> 8n : U32),(c >> 8n : U32),(d >> 8n : U32))
  Pix{(r * 65536 + g * 256 + channel(a,b,c,d) : U32)}

def pixel(+scene: Scene, +x: F32, +y: F32) -> Image:
  +l = (x + 0.25 : F32)
  +r = (x + 0.75 : F32)
  +a = (y + 0.25 : F32)
  +b = (y + 0.75 : F32)
  average(color(scene,l,a),color(scene,r,a),color(scene,l,b),color(scene,r,b))

def tile(n: Nat, +scene: Scene, +x: F32, +y: F32, +side: F32) -> Image:
  match n scene:
    case _ Scene{Solid{bg},Nil{}}: Pix{bg}
    case 0n s: pixel(s,x,y)
    case 1n++k _:
      +d = (side * 0.5 : F32)
      +r = (x + d : F32)
      +b = (y + d : F32)
      +u = (x + side : F32)
      +v = (y + side : F32)
      T.join(tile(k,clip(scene,Box{x,y,r,b}),x,y,d),tile(k,clip(scene,Box{r,y,u,b}),r,y,d),
        tile(k,clip(scene,Box{x,b,r,v}),x,b,d),tile(k,clip(scene,Box{r,b,u,v}),r,b,d))

type View is Data:
  View{left: F32, top: F32, scale: F32, viewport: Box}

def place(xs: List<&2,P.Edge>, +view: View) -> List<&2,P.Edge>:
  match xs:
    case Nil{}: []
    case P.Edge{x,y,u,v,dir} <> tail:
      View{+l,+t,+s,viewport} = view
      P.Edge{(l + x * s : F32),(t + y * s : F32),(l + u * s : F32),(t + v * s : F32),dir} <> place(tail,view)

# The initial odd winding paints the matte *outside* the viewport.
# Clip in the same four-sample pass as the paths so overflow cannot
# leak into contain's margins or the unused part of the transfer tree.
def bounded(key: T.Asset, view: View, layers: List<&2,Layer>) -> List<&2,Layer>:
  match key view:
    case T.Asset{url,w,h,bg} _: layers
    case T.Fitted{url,+w,+h,bg,mode,x,y,em} View{dx,dy,s,Box{a,b,c,d}}:
      +l = F32.clamp(a,0.0,U32.to_f32(w))
      +t = F32.clamp(b,0.0,U32.to_f32(h))
      +r = F32.clamp(c,0.0,U32.to_f32(w))
      +end = F32.clamp(d,0.0,U32.to_f32(h))
      Layer{Solid{bg},True{},1,[P.Edge{l,t,l,end,4294967295},P.Edge{r,t,r,end,1}]} <> layers

def render(+key: T.Asset, view: View, layers: List<&2,Layer>) -> String:
  +depth = T.side(key)
  stack = bounded(key,view,layers)
  T.pack(tile(depth,Scene{Solid{T.matte(key)},stack},0.0,0.0,U32.to_f32(U32.shln(1,depth))),"")
