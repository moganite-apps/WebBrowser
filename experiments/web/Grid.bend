# Resolve the template once per container at layout. Each row uses the
# same boundaries, including the last row when it has fewer items.
import Base
import ./GridTemplate.bend as G
import ./Content.bend as C
import ./Flex.bend as X
import ./Style.bend as S
import ./Values.bend as V
import ../reader/Flow.bend as F

def count(+mode: U32, items: U32, width: U32, +gap: U32, minimum: U32) -> U32:
  +capacity = U32.max(1,U32.min(32,((width + gap) / (U32.max(1,minimum) + gap) : U32)))
  +used = U32.max(1,U32.min(items,capacity))
  Bool.pick(U32,U32.is_eq(mode,G.fit()),used,Bool.pick(U32,U32.is_eq(mode,G.fill()),capacity,mode))

# Snap cumulative boundaries instead of rounding each width independently.
def equal(i: Nat, +n: U32, +space: U32, previous: U32) -> List<&2,U32>:
  match i:
    case 0n: []
    case 1n++left:
      +edge = (space * (n - U32.from_nat(left)) / n : U32)
      (edge - previous : U32) <> equal(left,n,space,edge)

def resolve(xs: List<&2,U32>, +em: U32, +w: U32, +vh: U32) -> List<&2,U32>:
  match xs:
    case Nil{}: []
    case +code <> rest:
      length = U32.min(8192,V.pixels(code,em,w,vh))
      Bool.pick(U32,(code < 5000000 : U32),length,code) <> resolve(rest,em,w,vh)

def distribute(xs: List<&2,U32>, +space: U32, +total: U32, part: U32, previous: U32) -> List<&2,U32>:
  match xs:
    case Nil{}: []
    case +v <> rest:
      +sum = (part + X.sub(v,5000000) : U32)
      +edge = (space * sum / total : U32)
      here = Bool.pick(U32,(v < 5000000 : U32),v,(edge - previous : U32))
      here <> distribute(rest,space,total,sum,edge)

def allocate(xs: List<&2,U32>, all: List<&2,U32>, room: U32, weight: U32) -> List<&2,U32>:
  match xs:
    case Nil{}: distribute(all,room,U32.max(100,weight),0,0)
    case +v <> rest:
      fixed = Bool.pick(U32,(v < 5000000 : U32),v,0)
      allocate(rest,all,X.sub(room,fixed),(weight + X.sub(v,5000000) : U32))

def columns(template: G.Template, items: U32, +width: U32, +gap: U32, em: U32, vh: U32) -> List<&2,U32>:
  match template:
    case G.Repeated{mode,code}:
      +minimum = U32.min(8192,V.pixels(code,em,width,vh))
      +n = count(mode,items,width,gap,minimum)
      space = U32.max((n * minimum : U32),X.sub(width,((n - 1) * gap : U32)))
      equal(U32.to_nat(n),n,space,0)
    case G.Explicit{codes}:
      +sizes = resolve(codes,em,width,vh)
      n = U32.from_nat(List.length(&2,U32,sizes))
      allocate(sizes,sizes,X.sub(width,((n - 1) * gap : U32)),0)

def position(+item: X.Item, width: U32, x: U32, first: Bool) -> X.Box:
  X.Item{b,X.Edges{mt,mr,mb,+ml,pt,pr,pb,pl},+span,cap,ht,g,s,al,+flags,dx,dy} = item
  +room = X.sub(width,(ml + pl + span + pr + mr : U32))
  offset = Bool.pick(U32,U32.is_eq(flags,3),(room / 2 : U32),Bool.pick(U32,U32.is_eq(flags,1),room,0))
  X.Box{item,(x + ml + offset : U32),U32.max(span,1),first}

# Measure as a block inside its track. Flex factors on a grid item have
# no effect. Its own children can still form a nested flex or grid group.
def cell(+node: C.Block, track: X.Track, +width: U32, x: U32, first: Bool, fs: F.Fonts, vh: U32) -> X.Box:
  X.Track{d,wr,j,a,r,c,w,h,bg} = track
  local : X.Track = X.Track{0,0,0,a,0,0,width,h,bg}
  position(X.measure(node,C.style_of(node),X.options(node),local,fs,vh),width,x,first)

def cells(nodes: List<&2,C.Block>, sizes: List<&2,U32>, +all: List<&2,U32>, +t: X.Track, +x: U32, first: Bool, +fs: F.Fonts, +vh: U32) -> List<&2,X.Box>:
  match nodes sizes:
    case Nil{} _: []
    case _ Nil{}: []
    case node <> rest +width <> +tail:
      X.Track{d,wr,j,a,r,gap,w,h,bg} = t
      here = cell(node,t,width,x,first,fs,vh)
      +end = List.is_empty(&2,U32,tail)
      next = Bool.pick(List<&2,U32>,end,all,tail)
      here <> cells(rest,next,all,t,Bool.pick(U32,end,0,(x + width + gap : U32)),end,fs,vh)

def layout(template: G.Template, style: S.Style, +t: X.Track, +nodes: List<&2,C.Block>, fs: F.Fonts, +vh: U32) -> List<&2,X.Box>:
  S.Style{f,b,z,l,k,al,u,i,mt,mr,mb,ml,pt,pr,pb,pl,v,m} = style
  X.Track{d,wr,j,a,r,c,w,h,bg} = t
  n = U32.from_nat(List.length(&2,C.Block,nodes))
  +sizes = columns(template,n,U32.min(8192,w),c,z,vh)
  cells(nodes,sizes,sizes,t,0,True{},fs,vh)
