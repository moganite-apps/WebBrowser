# Keep short spans of consecutive glyph blocks in their original list.
# The bounds include the 1024 px bias used by Draw. Non-glyphs remain
# interleaved in source order so that overlapping shapes compose as before.
import Base
import ../navigation/Bins.bend as B
import ../../../UniiBots/native/window/Draw.bend as D

# Offsets apply to text only. Shapes are already in screen coordinates.
# A page line must also pass the same top clip as Prims.move.
type Origin is Data:
  At{dx: U32, dy: U32, clip: U32}

type Index is Data:
  End{}
  Shape{one: D.Prims, next: Index}
  Span{start: D.Prims, count: U32, left: U32, top: U32, right: U32, bottom: U32, origin: Origin, next: Index}

def span(n: U32, start: D.Prims, l: U32, t: U32, r: U32, b: U32, origin: Origin, rest: Index) -> Index:
  match n:
    case 0: rest
    case k: Span{start,k,l,t,r,b,origin,rest}

def scan(ps: D.Prims, +n: U32, start: D.Prims, l: U32, t: U32, r: U32, b: U32, +at: Origin, rest: Index) -> Index:
  match ps n:
    case D.PBlk{+x,+y,a,c,d,f,g,h,i,j,+next} 63:
      Span{start,64,U32.min(x,l),U32.min(y,t),U32.max((x + 4 : U32),r),U32.max((y + 4 : U32),b),at,
        scan(next,0,next,4294967295,4294967295,0,0,at,rest)}
    case D.PBlk{+x,+y,a,c,d,f,g,h,i,j,tail} _:
      scan(tail,(n + 1 : U32),start,U32.min(x,l),U32.min(y,t),U32.max((x + 4 : U32),r),U32.max((y + 4 : U32),b),at,rest)
    case D.PBox{x,y,w,h,z,u,v,k,a,+next} _:
      span(n,start,l,t,r,b,at,Shape{D.PBox{x,y,w,h,z,u,v,k,a,D.PNil{}},scan(next,0,next,4294967295,4294967295,0,0,at,rest)})
    case D.PGrd{x,y,w,h,z,u,v,k,p,q,s,+next} _:
      span(n,start,l,t,r,b,at,Shape{D.PGrd{x,y,w,h,z,u,v,k,p,q,s,D.PNil{}},scan(next,0,next,4294967295,4294967295,0,0,at,rest)})
    case D.PShd{x,y,w,h,z,i,u,v,k,a,+next} _:
      span(n,start,l,t,r,b,at,Shape{D.PShd{x,y,w,h,z,i,u,v,k,a,D.PNil{}},scan(next,0,next,4294967295,4294967295,0,0,at,rest)})
    case D.PBeg{x,y,w,h,z,+next} _:
      span(n,start,l,t,r,b,at,Shape{D.PBeg{x,y,w,h,z,D.PNil{}},scan(next,0,next,4294967295,4294967295,0,0,at,rest)})
    case D.PEnd{x,y,w,h,z,+next} _:
      span(n,start,l,t,r,b,at,Shape{D.PEnd{x,y,w,h,z,D.PNil{}},scan(next,0,next,4294967295,4294967295,0,0,at,rest)})
    case D.PNil{} _: span(n,start,l,t,r,b,at,rest)

def layer(+ps: D.Prims, at: Origin, rest: Index) -> Index:
  scan(ps,0,ps,4294967295,4294967295,0,0,at,rest)

def over(ps: D.Prims, rest: Index) -> Index:
  layer(ps,At{0,0,0},rest)

def build(ps: D.Prims) -> Index:
  over(ps,End{})

# The middle of a wheel frame comes entirely from the previous image.
# Remove spans inside that band once, before querying each exposed cell.
# Preserve Draw.Bin.keep's one-pixel margin for boxes. Keep unfamiliar
# shapes, including both ends of a clip, in their original order.
def enclosed(one: D.Prims, lo: U32, hi: U32) -> Bool:
  match one:
    case D.PBox{x,+y,w,h,r,red,g,b,a,D.PNil{}}:
      ((y >= U32.to_f32(lo) + 1.0) && (y + h <= U32.to_f32(hi) - 1.0) : F32)
    case _: False{}

def keep_box(skip: Bool, one: D.Prims, rest: Index) -> Index:
  match skip:
    case True{}: rest
    case False{}: Shape{one,rest}

def edges(idx: Index, +lo: U32, +hi: U32) -> Index:
  match idx:
    case End{}: End{}
    case Shape{+one,next}:
      keep_box(enclosed(one,lo,hi),one,edges(next,lo,hi))
    case Span{ps,n,l,+t,r,+b,+at,next}:
      At{dx,+dy,clip} = at
      inside = ((t + dy >= lo + 1024) && (b + dy <= hi + 1024) : U32)
      span(Bool.pick(U32,inside,0,n),ps,l,t,r,b,at,edges(next,lo,hi))

def take(ps: D.Prims, +n: U32, +l: U32, +t: U32, +r: U32, +b: U32, +dx: U32, +dy: U32, rest: D.Prims) -> D.Prims:
  match ps n:
    case _ 0: rest
    case D.PBlk{bx,by,a,c,d,e,red,g,blue,alpha,tail} _:
      +x = (bx + dx : U32)
      +y = (by + dy : U32)
      hit = ((x + 4 > l) && (x < r) && (y + 4 > t) && (y < b) : U32)
      D.Prims.blk(hit,x,y,a,c,d,e,red,g,blue,alpha,take(tail,(n - 1 : U32),l,t,r,b,dx,dy,rest))
    case _ _: rest

# Query once per region. Keep exact half-open tests for both spans and
# individual masks, including masks crossing the edge of the toolbar.
def query(index: Index, +x: U32, +y: U32, +s: U32, +left: U32, +top: U32, +right: U32, +bottom: U32) -> D.Prims:
  match index:
    case End{}: D.PNil{}
    case Shape{one,next}: B.prepend(D.Bin.rect(one,x,y,s),query(next,x,y,s,left,top,right,bottom))
    case Span{start,n,l,t,r,b,At{+dx,+dy,clip},next}:
      +floor = U32.max(top,clip)
      hit = ((l + dx < right) && (t + dy < bottom) && (r + dx > left) && (b + dy > floor) : U32)
      more = query(next,x,y,s,left,top,right,bottom)
      take(start,Bool.pick(U32,hit,n,0),left,floor,right,bottom,dx,dy,more)

def region(index: Index, +x: U32, +y: U32, +s: U32, w: U32, h: U32) -> D.Prims:
  query(index,x,y,s,(x + 1024 : U32),(y + 1024 : U32),
    (U32.min(w,(x + s : U32)) + 1024 : U32),(U32.min(h,(y + s : U32)) + 1024 : U32))
