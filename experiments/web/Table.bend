# Resolve one set of column boundaries for the entire table at reflow.
# Each cell remains a normal group. The row renderer can then reuse the
# same boxes for backgrounds, wrapped text, links and image reservations.
import Base
import ./Grid.bend as Grid
import ./Content.bend as C
import ./Flex.bend as X
import ./FlexStyle.bend as O
import ./Style.bend as S
import ./Values.bend as V
import ../reader/Flow.bend as F

type Plan is Data:
  Plan{track: X.Track, boxes: List<&2,X.Box>}

type Row is Data:
  Row{items: List<&2,X.Item>, height: U32}

def span(role: O.Role) -> U32:
  match role:
    case O.Cell{n}: n
    case _: 1

def columns(xs: List<&2,C.Block>, +n: U32) -> U32:
  match xs:
    case Nil{}: n
    case v <> rest: columns(rest,(n + span(O.role(X.options(v))) : U32))

def row_cells(role: O.Role, +node: C.Block) -> List<&2,C.Block>:
  match role:
    case O.Row{}: X.children(node)
    case _: [node]

def cells(+node: C.Block) -> List<&2,C.Block>:
  row_cells(O.role(X.options(node)),node)

def count(xs: List<&2,C.Block>, n: U32) -> U32:
  match xs:
    case Nil{}: n
    case b <> rest: count(rest,U32.max(n,columns(cells(b),0)))

def height(style: S.Style, opts: O.Options, w: U32, vh: U32) -> U32:
  S.Style{f,bg,z,l,b,a,u,i,j,k,o,p,q,r,s,t,v,m} = style
  O.Options{d,wr,ju,al,rg,cg,g,sh,bs,sa,h,box,x,y,kind,layer} = opts
  X.size(h,z,w,vh,0,0)

def measure(xs: List<&2,C.Block>, +track: X.Track, +fs: F.Fonts, +vh: U32) -> List<&2,Row>:
  match xs:
    case Nil{}: []
    case +b <> rest:
      X.Track{d,wr,j,a,r,c,w,h,bg} = track
      +nodes = cells(b)
      # Preserve explicit-height spacer rows.
      content = Bool.pick(List<&2,C.Block>,List.is_empty(&2,C.Block,nodes),[b],nodes)
      Row{X.items(content,track,fs,vh),height(C.style_of(b),X.options(b),w,vh)} <> measure(rest,track,fs,vh)

def slots(x: X.Item) -> U32:
  X.Item{b,e,v,c,h,g,s,a,f,dx,dy} = x
  span(O.role(X.options(b)))

def repeat(n: Nat, +v: U32, tail: List<&2,U32>) -> List<&2,U32>:
  match n:
    case 0n: tail
    case 1n+m: v <> repeat(m,v,tail)

def preferred(xs: List<&2,X.Item>) -> List<&2,U32>:
  match xs:
    case Nil{}: []
    case +x <> rest:
      +n = slots(x)
      # A spanning title should not widen a short rank or icon column.
      v = Bool.pick(U32,U32.is_eq(n,1),U32.max(1,U32.min(8192,X.outer(x))),1)
      repeat(U32.to_nat(n),v,preferred(rest))

def merge(xs: List<&2,U32>, ys: List<&2,U32>) -> List<&2,U32>:
  match xs ys:
    case x <> a y <> b: U32.max(x,y) <> merge(a,b)
    case Nil{} rest: rest
    case rest Nil{}: rest

def widths(xs: List<&2,Row>, acc: List<&2,U32>) -> List<&2,U32>:
  match xs:
    case Nil{}: acc
    case Row{items,h} <> rest: widths(rest,merge(preferred(items),acc))

def sum(xs: List<&2,U32>, +cap: U32) -> U32:
  match xs:
    case Nil{}: 0
    case v <> rest: (U32.min(v,cap) + sum(rest,cap) : U32)

# Protect narrow columns while shrinking long text. Round against the
# remaining width so the last column always ends at the same pixel.
def distribute(xs: List<&2,U32>, +base: U32, +fixed: U32, +total: U32, +room: U32) -> List<&2,U32>:
  match xs:
    case Nil{}: []
    case +v <> rest:
      +own = U32.min(base,v)
      extra = X.share((room - fixed : U32),U32.to_f32((v - own : U32)),U32.to_f32((total - fixed : U32)))
      +size = (own + extra : U32)
      size <> distribute(rest,base,(fixed - own : U32),(total - v : U32),(room - size : U32))

def allocate(+xs: List<&2,U32>, +room: U32) -> List<&2,U32>:
  +total = sum(xs,8192)
  +protect = sum(xs,64)
  +base = Bool.pick(U32,(total <= room : U32),0,Bool.pick(U32,(protect <= room : U32),64,1))
  distribute(xs,base,sum(xs,base),total,room)

def place(xs: List<&2,X.Item>, +sizes: List<&2,U32>, +gap: U32, +x: U32, +first: Bool,
  +top: U32, +bottom: U32, +minimum: U32) -> List<&2,X.Box>:
  match xs:
    case Nil{}: []
    case +m <> rest:
      X.Item{b,X.Edges{mt,mr,mb,ml,pt,pr,pb,pl},v,c,h,g,s,a,f,dx,dy} = m
      +n = slots(m)
      +len = U32.to_nat(n)
      +span = (sum(List.take(&2,U32,sizes,len),8192) + (n - 1) * gap : U32)
      +left = U32.min(pl,(span / 2 : U32))
      +right = U32.min(pr,X.sub(span,(left + 1 : U32)))
      ed : X.Edges = X.Edges{top,0,bottom,0,pt,right,pb,left}
      height = U32.max(h,X.sub(minimum,(pt + pb : U32)))
      item : X.Item = X.Item{b,ed,v,c,height,g,s,0,0,dx,dy}
      box : X.Box = X.Box{item,x,U32.max(1,X.sub(span,(left + right : U32))),first}
      box <> place(rest,List.drop(&2,U32,sizes,len),gap,(x + span + gap : U32),False{},top,bottom,minimum)

def lines(xs: List<&2,Row>, +sizes: List<&2,U32>, +gap: U32, top: U32) -> List<&2,X.Box>:
  match xs:
    case Nil{}: []
    case Row{items,h} <> +rest:
      bottom = Bool.pick(U32,List.is_empty(&2,Row,rest),gap,0)
      row = place(items,sizes,gap,gap,True{},top,bottom,h)
      List.append(&2,X.Box,row,lines(rest,sizes,gap,0))

def layout(ok: Bool, +t: X.Track, nodes: List<&2,C.Block>, fs: F.Fonts, vh: U32, n: U32, +gap: U32) -> Plan:
  match ok:
    case False{}: Plan{t,X.arrange(t,nodes,fs,vh)}
    case True{}:
      X.Track{d,wr,j,a,r,c,+w,h,bg} = t
      +track : X.Track = X.Track{1,1,0,0,gap,gap,w,h,bg}
      +rows = measure(nodes,track,fs,vh)
      sizes = allocate(widths(rows,[]),(w - (n + 1) * gap : U32))
      Plan{track,lines(rows,sizes,gap,gap)}

def plan(kind: O.Role, style: S.Style, +t: X.Track, +nodes: List<&2,C.Block>, +fs: F.Fonts, +vh: U32) -> Plan:
  match kind:
    case O.Grid{template}:
      X.Track{d,wr,j,a,r,c,w,h,bg} = t
      +track : X.Track = X.Track{1,1,0,a,r,c,w,h,bg}
      Plan{track,Grid.layout(template,style,track,nodes,fs,vh)}
    case O.Table{code}:
      S.Style{f,b,z,l,k,al,u,i,mt,mr,mb,ml,pt,pr,pb,pl,v,m} = style
      X.Track{d,wr,j,a,r,c,+w,h,bg} = t
      +n = count(nodes,0)
      +gap = U32.min(V.pixels(code,z,w,vh),(w / (2 * (n + 1)) : U32))
      layout(((n > 0) && (n <= 32) && (n <= w / 2) : U32),t,nodes,fs,vh,n,gap)
    case _: Plan{t,X.arrange(t,nodes,fs,vh)}

def track(p: Plan) -> X.Track:
  Plan{t,xs} = p
  t

def boxes(p: Plan) -> List<&2,X.Box>:
  Plan{t,xs} = p
  xs
