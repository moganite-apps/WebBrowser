# Build link rectangles from the very lines sent to the reader's painter.
import Base
import ./Pages.bend as D
import ../reader/Article.bend as A
import ../reader/Flow.bend as L

type Box is Data:
  Box{id: U32, to: D.Route, top: U32, width: F32, left: U32, height: U32}

type Layout is Data:
  Layout{page: L.Page, links: List<&2, Box>, count: U32}

def page(l: Layout) -> L.Page:
  Layout{p,links,n} = l
  p

def links(l: Layout) -> List<&2, Box>:
  Layout{p,xs,n} = l
  xs

def count(l: Layout) -> U32:
  Layout{p,xs,n} = l
  n

def left(p: L.Page) -> U32:
  L.Page{x,h,rows} = p
  x

def bar() -> U32:
  52

def line_height() -> U32:
  35

def boxes(rows: List<&2,L.Line>, +id: U32, +target: D.Route,
  out: List<&2, Box>) -> List<&2, Box>:
  match rows:
    case Nil{}:
      out
    case L.Line{y,st,s} <> rest:
      boxes(rest,id,target,Box{id,target,y,L.measure(st,s),0,line_height()} <> out)

def paragraph(+st: L.Style, text: String, col: U32, pen: L.Pen) -> L.Pen:
  parts = List.filter(~String, ~L.nonempty, String.split(text, ' '))
  L.words(parts, st, U32.to_f32(col), L.measure(st, " "), [], 0.0, L.spaced(pen,st))

def link_style(fs: L.Fonts) -> L.Style:
  L.Fonts{normal,bold} = fs
  L.Style{bold,22.0,line_height(),18,0.0,0.37,0.33}

def bounds(p: L.Pen, id: U32, route: D.Route, tail: List<&2,Box>) -> List<&2,Box>:
  L.Pen{end,rows} = p
  boxes(rows,id,route,tail)

def attach(p: L.Pen, prev: List<&2,L.Line>) -> L.Pen:
  L.Pen{end,rows} = p
  L.Pen{end,List.append(&2,L.Line,rows,prev)}

def flow(items: List<&2,D.Item>, +fs: L.Fonts, +w: U32, +col: U32, pen: L.Pen,
  boxes: List<&2,Box>, n: U32) -> Layout:
  match items pen:
    case Nil{} L.Pen{y,rows}:
      Layout{L.Page{((w - col) / 2 : U32),(y + 52 : U32),List.reverse(&2,L.Line,rows)},boxes,n}
    case D.TextBlock{A.Block{role,s}} <> rest p:
      flow(rest,fs,w,col,paragraph(L.style(fs,role,w),s,col,p),boxes,n)
    case D.Anchor{target,s} <> rest L.Pen{y,prev}:
      +next = paragraph(link_style(fs),s,col,L.Pen{y,[]})
      +id = (n + 1 : U32)
      flow(rest,fs,w,col,attach(next,prev),bounds(next,id,target,boxes),id)

def build(items: List<&2,D.Item>, fs: L.Fonts, +w: U32) -> Layout:
  margin = Bool.pick(U32,(w < 480 : U32),20,40)
  col = U32.min(620,(w - U32.min(w,(margin * 2 : U32)) : U32))
  flow(items,fs,w,col,L.Pen{26,[]},[],0)

def load(dir: String, route: D.Route, fs: L.Fonts, w: U32) -> IO(Layout):
  do IO<Layout>:
    items : List<&2,D.Item> <- D.load(dir,route)
    return build(items,fs,w)

def target(xs: List<&2,Box>, +id: U32) -> Maybe<&2, D.Route>:
  match xs:
    case Nil{}:
      None{}
    case Box{k,to,y,width,x,h} <> rest:
      Bool.pick(Maybe<&2,D.Route>,U32.is_eq(k,id),Some{to},target(rest,id))

# Convert from window pixels before hit testing. Right and bottom are exclusive.
def hit(xs: List<&2,Box>, +x: F32, +y: F32) -> U32:
  match xs:
    case Nil{}:
      0
    case Box{id,to,+top,w,+left,h} <> rest:
      inside = ((x >= U32.to_f32(left)) && (x < U32.to_f32(left) + w) && (y >= U32.to_f32(top)) && (y < U32.to_f32((top + h : U32))) : F32)
      Bool.pick(U32,inside,id,hit(rest,x,y))

def link_at(+l: Layout, x: F32, +y: F32, scroll: U32) -> U32:
  local_x = (x - U32.to_f32(left(page(l))) : F32)
  local_y = (y - U32.to_f32(bar()) + U32.to_f32(scroll) : F32)
  Bool.pick(U32,(y < U32.to_f32(bar()) : F32),0,hit(links(l),local_x,local_y))

def reveal(xs: List<&2,Box>, +id: U32, +pos: F32, +h: U32) -> F32:
  match xs:
    case Nil{}:
      pos
    case Box{k,t,+y,w,x,height} <> rest:
      low = F32.max(0.0,(U32.to_f32((y + height + 8 : U32)) - U32.to_f32(h) : F32))
      high = U32.to_f32((U32.max(y,8) - 8 : U32))
      reveal(rest,id,Bool.pick(F32,U32.is_eq(k,id),F32.clamp(pos,low,high),pos),h)
