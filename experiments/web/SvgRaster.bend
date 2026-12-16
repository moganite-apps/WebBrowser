# A painted layer carries the winding shared by a square and just the
# edges that can still change it. A flat opaque layer hides everything below.
import Base
import ./SvgPath.bend as P
import ./Photo.bend as T

type Layer is Data:
  Layer{rgb: U32, even: Bool, wind: U32, edges: List<&2,P.Edge>}

type Scene is Data:
  Scene{base: U32, layers: List<&2,Layer>}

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

def stack(test: U32 & List<&2,P.Edge>, +rgb: U32, even: Bool, lower: Scene) -> Scene:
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
    case Scene{bg,Nil{}}: bg
    case Scene{bg,Layer{rgb,even,wind,es} <> rest}:
      Bool.pick(U32,inside(even,sample(es,x,y,wind)),rgb,color(Scene{bg,rest},x,y))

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
    case _ Scene{bg,Nil{}}: Pix{bg}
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
  View{left: F32, top: F32, scale: F32}

def place(xs: List<&2,P.Edge>, +view: View) -> List<&2,P.Edge>:
  match xs:
    case Nil{}: []
    case P.Edge{x,y,u,v,dir} <> tail:
      View{+l,+t,+s} = view
      P.Edge{(l + x * s : F32),(t + y * s : F32),(l + u * s : F32),(t + v * s : F32),dir} <> place(tail,view)

def render(+key: T.Asset, layers: List<&2,Layer>) -> String:
  T.Asset{url,w,h,bg} = key
  +depth = T.side(key)
  T.pack(tile(depth,Scene{bg,layers},0.0,0.0,U32.to_f32(U32.shln(1,depth))),"")
