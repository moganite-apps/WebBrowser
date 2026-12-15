# Keep line geometry next to the common reader layout. Both picking and
# painting use the same rounded x, baseline box and measured advance.
import Base
import ./Photo.bend as T
import ./Gallery.bend as G
import ../../../UniiBots/native/window/Font.bend as Font
import ./Values.bend as V
import ./Style.bend as S
import ./Content.bend as C
import ../navigation/Layout.bend as L
import ../navigation/Pages.bend as D
import ../reader/Flow.bend as F
import ../reader/Article.bend as A

type Mark is Data:
  Mark{y: U32, h: U32, x: U32, width: F32, color: U32, line: U32, link: U32}

type Fill is Data:
  Fill{x: U32, top: U32, width: U32, height: U32, bg: U32}

type Canvas is Data:
  Default{}
  Styled{bg: U32, marks: List<&2,Mark>, fills: List<&2,Fill>, images: List<&2,T.Slot>}

type Paper is Data:
  Paper{doc: C.Document, canvas: Canvas, images: G.State}

type Column is Data:
  Column{x: U32, width: U32, left: U32, outer: U32, top: U32, bottom: U32, before: U32, after: U32}

def sub(a: U32, +b: U32) -> U32:
  (U32.max(a,b) - b : U32)

def size(+code: U32, em: U32, +w: U32, h: U32) -> U32:
  Bool.pick(U32,U32.is_eq(code,6000000),w,V.pixels(code,em,w,h))

def column(s: S.Style, x: U32, +w: U32, +vh: U32) -> Column:
  S.Style{fg,bg,+z,line,bold,align,under,hide,mt,+mr,mb,+ml,pt,pr,pb,pl,width,limit} = s
  +left = U32.min((w / 3 : U32),V.pixels(ml,z,w,vh))
  right = U32.min((w / 3 : U32),V.pixels(mr,z,w,vh))
  +pad = U32.min((w / 4 : U32),V.pixels(pl,z,w,vh))
  +pad2 = U32.min((w / 4 : U32),V.pixels(pr,z,w,vh))
  +room = sub(w,(left + right + pad + pad2 : U32))
  +span = U32.min(room,U32.min(size(width,z,w,vh),size(limit,z,w,vh)))
  +extra = (room - span : U32)
  auto = Bool.pick(U32,U32.is_eq(ml,6000000),Bool.pick(U32,U32.is_eq(mr,6000000),(extra / 2 : U32),extra),0)
  +origin = (x + left + auto : U32)
  Column{(origin + pad : U32),U32.max(1,span),origin,(span + pad + pad2 : U32),U32.min(2048,V.pixels(pt,z,w,vh)),
    U32.min(2048,V.pixels(pb,z,w,vh)),U32.min(2048,V.pixels(mt,z,w,vh)),U32.min(2048,V.pixels(mb,z,w,vh))}

def channel(+rgb: U32, div: U32) -> F32:
  (U32.to_f32(((rgb / div) % 256 : U32)) / 255.0 : F32)

def font(s: S.Style, fs: F.Fonts) -> F.Style:
  S.Style{+fg,bg,+z,line,bold,align,under,hide,t,r,b,l,i,j,k,o,w,m} = s
  F.Fonts{normal,strong} = fs
  +height = U32.min(240,U32.max(z,V.pixels(line,z,z,z)))
  F.Style{Bool.pick(Font.Face,U32.is_eq(bold,1),strong,normal),U32.to_f32(z),height,0,
    channel(fg,65536),channel(fg,256),channel(fg,1)}

def align(code: U32, extra: U32) -> U32:
  match code:
    case 1: (extra / 2 : U32)
    case 2: extra
    case _: 0

type Detail is Data:
  Detail{links: List<&2,L.Box>, marks: List<&2,Mark>}

# Left-aligned undecorated text was already measured during wrapping.
def advance(needed: Bool, width: U32, st: F.Style, text: String) -> F32:
  match needed:
    case False{}: 0.0
    case True{}: F32.min(U32.to_f32(width),F.measure(st,text))

def detail(rows: List<&2,F.Line>, old: Detail, +style: S.Style, +col: Column, +target: D.Route, +id: U32) -> Detail:
  match rows old:
    case Nil{} d: d
    case F.Line{+y,+st,text} <> rest Detail{+boxes,marks}:
      S.Style{fg,bg,z,l,bold,+a,+line,hide,t,r,b,p,i,j,k,o,w,m} = style
      Column{x,+span,left,ow,pt,pb,mt,mb} = col
      +height = F.height(st)
      +width = advance(Bool.not(U32.is_zero(a) && U32.is_zero(line) && U32.is_zero(id)),span,st,text)
      +start = (x + align(a,sub(span,F32.to_u32(F32.round(width)))) : U32)
      +link : L.Box = L.Box{id,target,y,width,start,height}
      box = Bool.pick(List<&2,L.Box>,U32.is_zero(id),boxes,link <> boxes)
      mark : Mark = Mark{y,height,start,width,fg,line,id}
      detail(rest,Detail{box,mark <> marks},style,col,target,id)

type Pen is Data:
  Pen{end: U32, after: U32, lines: List<&2,F.Line>, links: List<&2,L.Box>, count: U32,
    marks: List<&2,Mark>, fills: List<&2,Fill>}

def finish(d: Detail, y: U32, after: U32, lines: List<&2,F.Line>, n: U32, fills: List<&2,Fill>) -> Pen:
  Detail{links,marks} = d
  Pen{y,after,lines,links,n,marks,fills}

def extend(p: F.Pen, s: S.Style, col: Column, to: D.Route, +id: U32, previous: Detail, old: List<&2,F.Line>,
  n: U32, after: U32, pb: U32, left: U32, +start: U32, outer: U32, +bg: U32, paper: U32, +fills: List<&2,Fill>) -> Pen:
  F.Pen{y,+rows} = p
  +end = (y + pb : U32)
  fill : Fill = Fill{left,start,outer,(end - start : U32),bg}
  out = Bool.pick(List<&2,Fill>,U32.is_eq(bg,paper),fills,fill <> fills)
  # F.Pen stores a block in reverse. Build marks in the same order as the
  # accumulated lines before reversing both once at the end of the document.
  finish(detail(List.reverse(&2,F.Line,rows),previous,s,col,to,id),end,after,
    List.append(&2,F.Line,rows,old),U32.max(n,id),out)

def write(p: Pen, +s: S.Style, +col: Column, fs: F.Fonts, text: String, to: D.Route, +id: U32, paper: U32) -> Pen:
  Pen{y,prev,old,boxes,n,marks,+fills} = p
  S.Style{fg,+bg,z,line,bold,a,u,hide,t,r,b,l,i,j,k,o,w,m} = s
  Column{x,+span,left,outer,pt,pb,before,after} = col
  +start = (y + U32.max(before,prev) : U32)
  +rows = L.paragraph(font(s,fs),text,span,F.Pen{(start + pt : U32),[]})
  extend(rows,s,col,to,id,Detail{boxes,marks},old,n,after,pb,left,start,outer,bg,paper,fills)

def next(p: Pen) -> U32:
  Pen{y,a,l,b,n,m,f} = p
  (n + 1 : U32)

# Reserve space once. Arrival changes pixels only, even for an image link.
type Dims is Data:
  Dims{width: U32, height: U32}

type Reservation is Data:
  Reservation{pen: Pen, slot: T.Slot}

def dimensions(+a: U32, +b: U32, +span: U32, css: U32) -> Dims:
  fallback = Bool.pick(U32,U32.is_zero(b),160,U32.max(1,(b * 16 / 9 : U32)))
  +aw = Bool.pick(U32,U32.is_zero(a),fallback,a)
  +ah = Bool.pick(U32,U32.is_zero(b),U32.max(1,(aw * 9 / 16 : U32)),b)
  +w = U32.min(384,Bool.pick(U32,U32.is_eq(css,6000000),U32.min(span,aw),span))
  +h = U32.min(256,U32.max(1,(w * ah / aw : U32)))
  Dims{U32.max(1,U32.min(w,(256 * aw / ah : U32))),h}

def width(pair: Dims) -> U32:
  Dims{w,h} = pair
  w

def height(pair: Dims) -> U32:
  Dims{w,h} = pair
  h

def pen(pair: Reservation) -> Pen:
  Reservation{p,slot} = pair
  p

def slot(pair: Reservation) -> T.Slot:
  Reservation{p,item} = pair
  item

def reserve(p: Pen, +s: S.Style, col: Column, fs: F.Fonts, src: String, aw: U32, ah: U32, +to: String, alt: String) -> Reservation:
  Pen{y,prev,+lines,+boxes,+n,+marks,+fills} = p
  S.Style{fg,+bg,+z,line,bold,a,u,hide,t,r,b,l,i,j,k,o,css,m} = s
  Column{x,+span,left,outer,pt,pb,before,after} = col
  +dims = dimensions(aw,ah,span,css)
  +w = width(dims)
  +h = height(dims)
  +start = (y + U32.max(before,prev) + pt : U32)
  +pos = (x + align(a,(span - w : U32)) : U32)
  +id = Bool.pick(U32,String.is_empty(to),0,(n + 1 : U32))
  link : L.Box = L.Box{id,D.Web{to},start,U32.to_f32(w),pos,h}
  links = Bool.pick(List<&2,L.Box>,U32.is_zero(id),boxes,link <> boxes)
  +st = font(s,fs)
  +fh = F.height(st)
  +show = ((h >= fh) && (w >= z) : U32)
  row : F.Line = F.Line{start,st,String.take(alt,U32.to_nat((w / U32.max(z,1) : U32)))}
  mark : Mark = Mark{start,fh,pos,U32.to_f32(w),fg,0,id}
  pen : Pen = Pen{(start + h + pb : U32),after,Bool.pick(List<&2,F.Line>,show,row <> lines,lines),links,
    U32.max(n,id),Bool.pick(List<&2,Mark>,show,mark <> marks,marks),Fill{pos,start,w,h,bg} <> fills}
  Reservation{pen,T.Slot{T.Asset{src,w,h,bg},pos,start}}

def slots(c: Canvas) -> List<&2,T.Slot>:
  match c:
    case Default{}: []
    case Styled{bg,marks,fills,images}: images

def gallery(p: Paper) -> G.State:
  Paper{doc,c,g} = p
  g

def wake(+c: Canvas, g: G.State, moved: Bool) -> G.State:
  G.wake(g,moved && Bool.not(List.is_empty(&2,T.Slot,slots(c))))

def flow(xs: List<&2,C.Block>, +fs: F.Fonts, +x: U32, +w: U32, +vh: U32, +bg: U32, tail: U32, +p: Pen, images: List<&2,T.Slot>) -> L.Layout & Canvas:
  match xs:
    case Nil{}:
      Pen{y,margin,lines,links,n,marks,fills} = p
      page : F.Page = F.Page{0,(y + margin + tail : U32),List.reverse(&2,F.Line,lines)}
      (L.Layout{page,links,n},Styled{bg,List.reverse(&2,Mark,marks),fills,List.reverse(&2,T.Slot,images)})
    case C.Picture{+s,url,aw,ah,to,alt} <> rest:
      +out = reserve(p,s,column(s,x,w,vh),fs,url,aw,ah,to,alt)
      flow(rest,fs,x,w,vh,bg,tail,pen(out),slot(out) <> images)
    case C.Block{+s,D.TextBlock{A.Block{role,text}}} <> rest:
      pen = write(p,s,column(s,x,w,vh),fs,text,D.Index{},0,bg)
      flow(rest,fs,x,w,vh,bg,tail,pen,images)
    case C.Block{+s,D.Anchor{to,text}} <> rest:
      pen = write(p,s,column(s,x,w,vh),fs,text,to,next(p),bg)
      flow(rest,fs,x,w,vh,bg,tail,pen,images)

def article(s: S.Style, col: Column, blocks: List<&2,C.Block>, fs: F.Fonts, h: U32) -> L.Layout & Canvas:
  S.Style{fg,bg,z,line,bold,a,u,hide,t,r,b,l,i,j,k,o,w,m} = s
  Column{x,span,left,outer,pt,pb,mt,mb} = col
  flow(blocks,fs,x,span,h,bg,(pb + mb : U32),Pen{(mt + pt : U32),0,[],[],0,[],[]},[])

def build(doc: C.Document, fs: F.Fonts, w: U32, +h: U32) -> L.Layout & Canvas:
  match doc:
    case C.Reader{items}: (L.build(items,fs,w),Default{})
    case C.Styled{+s,blocks}: article(s,column(s,0,w,h),blocks,fs,h)
