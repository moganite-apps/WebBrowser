# Keep line geometry next to the common reader layout. Both picking and
# painting use the same rounded x, baseline box and measured advance.
import Base
import ./Background.bend as Bg
import ./Inline.bend as I
import ./Photo.bend as T
import ./Gallery.bend as G
import ./Flex.bend as X
import ./FlexStyle.bend as O
import ./Table.bend as Table
import ./Values.bend as V
import ./Style.bend as S
import ./Content.bend as C
import ../navigation/Layout.bend as L
import ../navigation/Pages.bend as D
import ../reader/Flow.bend as F
import ../reader/Article.bend as A

type Mark is Data:
  Mark{y: U32, h: U32, x: U32, width: F32, color: U32, line: U32, link: U32, bold: U32}

type Fill is Data:
  Fill{x: U32, top: U32, width: U32, height: U32, bg: U32}
  Texture{key: T.Asset, x: U32, top: U32, width: U32, height: U32, crop_x: U32, crop_y: U32}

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

def channel(rgb: U32, div: U32) -> F32:
  X.channel(rgb,div)

def font(s: S.Style, fs: F.Fonts) -> F.Style:
  X.font(s,fs)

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
      mark : Mark = Mark{y,height,start,width,fg,line,id,bold}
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
type Reservation is Data:
  Reservation{pen: Pen, slot: T.Slot}

def pen(pair: Reservation) -> Pen:
  Reservation{p,slot} = pair
  p

def slot(pair: Reservation) -> T.Slot:
  Reservation{p,item} = pair
  item

# Decorative backgrounds have no alt row. Keep their exact CSS size
# when it fits the column and the existing image area budget.
def photo_size(exact: Bool, aw: U32, ah: U32, span: U32, css: U32) -> X.Dims:
  match exact:
    case True{}: X.Dims{aw,ah}
    case False{}: X.dimensions(aw,ah,span,css)

def reserve(p: Pen, +s: S.Style, col: Column, fs: F.Fonts, src: String, +aw: U32, +ah: U32, +to: String, +alt: String) -> Reservation:
  Pen{y,prev,+lines,+boxes,+n,+marks,+fills} = p
  S.Style{fg,+bg,+z,line,bold,a,u,hide,t,r,b,l,i,j,k,o,css,m} = s
  Column{x,+span,left,outer,pt,pb,before,after} = col
  +decorative = String.is_empty(alt)
  +dims = photo_size(decorative && T.valid(aw,ah) && (aw <= span : U32),aw,ah,span,css)
  +w = X.width(dims)
  +h = X.height(dims)
  +start = (y + U32.max(before,prev) + pt : U32)
  +pos = (x + align(a,(span - w : U32)) : U32)
  +id = Bool.pick(U32,String.is_empty(to),0,(n + 1 : U32))
  link : L.Box = L.Box{id,D.Web{to},start,U32.to_f32(w),pos,h}
  links = Bool.pick(List<&2,L.Box>,U32.is_zero(id),boxes,link <> boxes)
  +st = font(s,fs)
  +fh = F.height(st)
  +show = Bool.not(decorative) && ((h >= fh) && (w >= z) : U32)
  row : F.Line = F.Line{start,st,String.take(alt,U32.to_nat((w / U32.max(z,1) : U32)))}
  mark : Mark = Mark{start,fh,pos,U32.to_f32(w),fg,0,id,bold}
  pen : Pen = Pen{(start + h + pb : U32),after,Bool.pick(List<&2,F.Line>,show,row <> lines,lines),links,
    U32.max(n,id),Bool.pick(List<&2,Mark>,show,mark <> marks,marks),Fill{pos,start,w,h,bg} <> fills}
  Reservation{pen,T.Slot{T.Asset{src,w,h,bg},pos,start}}

# The gallery schedules both kinds. Only foreground images are blitted
# after the text. A background never adds a line, a link or a placeholder.
def textures(xs: List<&2,Fill>, out: List<&2,T.Slot>) -> List<&2,T.Slot>:
  match xs:
    case Nil{}: out
    case Texture{k,x,y,w,h,a,b} <> rest: textures(rest,T.Slot{k,x,y} <> out)
    case _ <> rest: textures(rest,out)

def slots(c: Canvas) -> List<&2,T.Slot>:
  match c:
    case Default{}: []
    case Styled{bg,marks,fills,images}: textures(fills,images)

def photos(c: Canvas) -> List<&2,T.Slot>:
  match c:
    case Default{}: []
    case Styled{bg,marks,fills,images}: images

def gallery(p: Paper) -> G.State:
  Paper{doc,c,g} = p
  g

def wake(+c: Canvas, g: G.State, moved: Bool) -> G.State:
  G.wake(g,moved && Bool.not(List.is_empty(&2,T.Slot,slots(c))))

# A fragment owns local coordinates until its siblings have been measured.
# The same translation is applied to ink, backgrounds, links and images.
type Scene is Data:
  Scene{pen: Pen, images: List<&2,T.Slot>}

type Piece is Data:
  Piece{box: X.Box, scene: Scene, height: U32}

def blank(id: U32) -> Pen:
  Pen{0,0,[],[],id,[],[]}

def count(p: Scene) -> U32:
  Scene{Pen{y,m,ls,bs,id,ms,fs},slots} = p
  id

def scene_pen(p: Scene) -> Pen:
  Scene{v,x} = p
  v

def scene_images(p: Scene) -> List<&2,T.Slot>:
  Scene{v,x} = p
  x

def length(p: Scene) -> U32:
  Scene{Pen{y,m,ls,bs,id,ms,fs},slots} = p
  y

def background(s: S.Style) -> U32:
  S.Style{fg,bg,z,line,bold,a,u,hide,t,r,b,l,i,j,k,o,w,m} = s
  bg

# Local positions may be negative before adding ancestor padding and page
# offsets. Keep the signed displacement in U32 until the final translation.
def coordinate(+n: U32, final: Bool) -> U32:
  Bool.pick(U32,final && (n >= 2147483648 : U32),0,n)

def lines_at(xs: List<&2,F.Line>, +y: U32, +final: Bool, tail: List<&2,F.Line>) -> List<&2,F.Line>:
  match xs:
    case Nil{}: tail
    case F.Line{t,s,text} <> rest: F.Line{coordinate((t + y : U32),final),s,text} <> lines_at(rest,y,final,tail)

def marks_at(xs: List<&2,Mark>, +x: U32, +y: U32, +final: Bool, tail: List<&2,Mark>) -> List<&2,Mark>:
  match xs:
    case Nil{}: tail
    case Mark{t,h,l,w,c,line,i,bold} <> rest:
      Mark{coordinate((t + y : U32),final),h,coordinate((l + x : U32),final),w,c,line,i,bold} <> marks_at(rest,x,y,final,tail)

def links_at(xs: List<&2,L.Box>, +x: U32, +y: U32, +final: Bool, tail: List<&2,L.Box>) -> List<&2,L.Box>:
  match xs:
    case Nil{}: tail
    case L.Box{i,to,t,w,l,h} <> rest:
      L.Box{i,to,coordinate((t + y : U32),final),w,coordinate((l + x : U32),final),h} <> links_at(rest,x,y,final,tail)

def fills_at(xs: List<&2,Fill>, +x: U32, +y: U32, +final: Bool, tail: List<&2,Fill>) -> List<&2,Fill>:
  match xs:
    case Nil{}: tail
    case Texture{k,l,t,w,h,a,b} <> rest:
      Texture{k,coordinate((l + x : U32),final),coordinate((t + y : U32),final),w,h,a,b} <> fills_at(rest,x,y,final,tail)
    case Fill{l,t,w,h,c} <> rest:
      Fill{coordinate((l + x : U32),final),coordinate((t + y : U32),final),w,h,c} <> fills_at(rest,x,y,final,tail)

def images_at(xs: List<&2,T.Slot>, +x: U32, +y: U32, +final: Bool, tail: List<&2,T.Slot>) -> List<&2,T.Slot>:
  match xs:
    case Nil{}: tail
    case T.Slot{a,l,t} <> rest: T.Slot{a,coordinate((l + x : U32),final),coordinate((t + y : U32),final)} <> images_at(rest,x,y,final,tail)

def target(role: O.Role, box: L.Box, links: List<&2,L.Box>) -> List<&2,L.Box>:
  match role:
    case O.Normal{}: box <> links
    case O.Grid{template}: box <> links
    case _: links

def targets(node: C.Block, +id: U32, x: U32, y: U32, w: U32, h: U32, links: List<&2,L.Box>) -> List<&2,L.Box>:
  match node:
    case C.Group{s,o,C.Block{st,D.Anchor{to,text}} <> Nil{}}:
      # Only an anchor that owns the box can extend into its padding.
      target(O.role(o),L.Box{id,to,y,U32.to_f32(w),x,h},links)
    case _: links

# Resolve each axis against the padding box once per layout. Percentages
# can move an oversized image to the left or up. Crop the source in that
# case, keeping the original bitmap dimensions in the gallery key.
type Cut is Data:
  Cut{offset: U32, skip: U32, visible: U32}

def crop(+negative: Bool, +delta: U32, room: U32, picture: U32) -> Cut:
  +skip = Bool.pick(U32,negative,delta,0)
  +at = Bool.pick(U32,negative,0,delta)
  Cut{at,skip,U32.min(sub(room,at),sub(picture,skip))}

def axis(+code: U32, +room: U32, +pic: U32, em: U32) -> Cut:
  +n = (code % 7000000 : U32)
  +reverse = (n >= 3000000 : U32) && (pic > room : U32)
  +gap = (U32.max(room,pic) - U32.min(room,pic) : U32)
  crop(Bool.not(U32.is_eq(Bool.to_u32(reverse),Bool.to_u32((code >= 7000000 : U32)))),V.pixels(n,em,gap,0),room,pic)

def clipped(a: Cut, b: Cut, k: T.Asset, x: U32, y: U32, +under: List<&2,Fill>) -> List<&2,Fill>:
  Cut{l,s,+w} = a
  Cut{t,v,+h} = b
  keep = ((w > 0) && (h > 0) && (w + h > 2) : U32)
  Bool.pick(List<&2,Fill>,keep,Texture{k,(x + l : U32),(y + t : U32),w,h,s,v} <> under,under)

def picture(fitted: Bool, src: String, dx: U32, dy: U32, sw: U32, sh: U32, +em: U32, bg: U32,
  x: U32, y: U32, +w: U32, +h: U32, +under: List<&2,Fill>) -> List<&2,Fill>:
  match fitted:
    case True{}:
      # Reserve only the destination, even if cover will crop a panorama.
      key : T.Asset = T.Fitted{src,w,h,bg,U32.is_eq(sw,Bg.cover()),dx,dy,em}
      ok = T.valid(w,h) && (w + h > 2 : U32)
      Bool.pick(List<&2,Fill>,ok,Texture{key,x,y,w,h,0,0} <> under,under)
    case False{}:
      +iw = size(sw,em,w,0)
      +ih = size(sh,em,h,0)
      asset : T.Asset = T.Asset{src,iw,ih,bg}
      out = clipped(axis(dx,w,iw,em),axis(dy,h,ih,em),asset,x,y,under)
      Bool.pick(List<&2,Fill>,T.valid(iw,ih),out,under)

def surface(layer: Bg.Layer, s: S.Style, x: U32, y: U32, +w: U32, +h: U32, +under: List<&2,Fill>) -> List<&2,Fill>:
  match layer s:
    case Bg.Layer{src,dx,dy,+sw,+sh} S.Style{fg,bg,em,line,bold,align,u,hide,t,r,b,l,i,j,k,o,a,m}:
      picture(Bg.fitted(sw,sh),src,dx,dy,sw,sh,em,bg,x,y,w,h,under)
    case _ _: under

def backdrop(node: C.Block, x: U32, y: U32, w: U32, h: U32, under: List<&2,Fill>) -> List<&2,Fill>:
  match node:
    case C.Group{s,opt,children}: surface(O.layer(opt),s,x,y,w,h,under)
    case _: under

def paste(prev: Scene, piece: Piece, left: U32, top: U32, +height: U32, end: U32, margin: U32, paper: U32, +final: Bool) -> Scene:
  Scene{Pen{old,after,lines,links,n,marks,+fills},images} = prev
  Piece{X.Box{X.Item{+node,X.Edges{mt,mr,mb,ml,pt,pr,pb,+pl},base,cap,h,g,s,a,f,dx,dy},offset,w,first},
    Scene{Pen{sz,m,ls,bs,+id,ms,fs},slots},natural} = piece
  +bg = background(C.style_of(node))
  +sx = X.shift(left,dx)
  +sy = X.shift(top,dy)
  +x = coordinate(sx,final)
  +y = coordinate(sy,final)
  +l = (sx + pl : U32)
  +t = (sy + pt : U32)
  +width = (w + pl + pr : U32)
  solid = Bool.pick(List<&2,Fill>,U32.is_eq(bg,paper),fills,Fill{x,y,width,height,bg} <> fills)
  under = backdrop(node,x,y,width,height,solid)
  boxes = targets(node,id,x,y,width,height,links_at(bs,l,t,final,links))
  p : Pen = Pen{end,margin,lines_at(ls,t,final,lines),boxes,id,marks_at(ms,l,t,final,marks),fills_at(fs,l,t,final,under)}
  Scene{p,images_at(slots,l,t,final,images)}

def extent(p: Piece) -> U32:
  Piece{X.Box{X.Item{b,X.Edges{t,r,y,l,i,j,k,o},base,cap,h,g,s,a,f,x,d},pos,w,first},sc,v} = p
  (t + v + y : U32)

def first(p: Piece) -> Bool:
  Piece{X.Box{m,x,w,begin},sc,h} = p
  begin

def tallest(xs: List<&2,Piece>, stop: Bool) -> U32:
  match xs stop:
    case +m <> rest False{}:
      Bool.pick(U32,first(m),0,U32.max(extent(m),tallest(rest,first(m))))
    case _ _: 0

def row_size(reset: Bool, previous: U32, +p: Piece, rest: List<&2,Piece>, minimum: U32) -> U32:
  match reset:
    case False{}: previous
    case True{}: U32.max(minimum,U32.max(extent(p),tallest(rest,False{})))

def rows(xs: List<&2,Piece>, +sc: Scene, +t: X.Track, +top: U32, +line: U32) -> Scene:
  match xs:
    case Nil{}: sc
    case +p <> +rest:
      Piece{X.Box{X.Item{b,X.Edges{mt,mr,mb,ml,pt,pr,pb,pl},base,cap,ht,g,s,+a,f,dx,dy},x,w,+reset},c,+h} = p
      X.Track{d,wrap,j,al,gap,cg,width,minimum,bg} = t
      +start = Bool.pick(U32,reset && (line > 0 : U32),(top + line + gap : U32),top)
      +size = row_size(reset,line,p,rest,Bool.pick(U32,U32.is_zero(wrap),minimum,0))
      +free = sub(size,extent(p))
      y = (start + mt + X.distribute(a,free,0,1) : U32)
      height = Bool.pick(U32,U32.is_zero(a) && U32.is_zero(ht),(h + free : U32),h)
      next = paste(sc,p,x,y,height,(start + size : U32),0,bg,False{})
      rows(rest,next,t,start,size)

def total(xs: List<&2,Piece>, +gap: U32) -> U32:
  match xs:
    case Nil{}: 0
    case m <> +rest: (extent(m) + Bool.pick(U32,List.is_empty(&2,Piece,rest),0,gap) + total(rest,gap) : U32)

def stack(xs: List<&2,Piece>, sc: Scene, +t: X.Track, +size: U32, +free: U32, +n: U32, +i: U32, +y: U32) -> Scene:
  match xs:
    case Nil{}: sc
    case +p <> rest:
      Piece{X.Box{X.Item{b,X.Edges{mt,mr,mb,ml,pt,pr,pb,pl},base,cap,ht,g,s,a,f,dx,dy},x,w,begin},c,+h} = p
      X.Track{d,wrap,j,al,gap,cg,width,minimum,bg} = t
      +offset = (y + X.distribute(j,free,i,n) : U32)
      +len = extent(p)
      at = Bool.pick(U32,U32.is_eq(d,4),sub(size,(offset + len : U32)),offset)
      next = paste(sc,p,x,(at + mt : U32),h,size,0,bg,False{})
      stack(rest,next,t,size,free,n,(i + 1 : U32),(y + len + gap : U32))

def arrange(side: Bool, +t: X.Track, +xs: List<&2,Piece>, id: U32) -> Scene:
  match side:
    case True{}: rows(xs,Scene{blank(id),[]},t,0,0)
    case False{}:
      X.Track{d,wrap,j,al,gap,cg,width,h,bg} = t
      +used = total(xs,gap)
      stack(xs,Scene{blank(id),[]},t,U32.max(used,h),sub(h,used),U32.from_nat(List.length(&2,Piece,xs)),0,0)

# The same snapped boundaries drive painting, picking and reservations.
# Coalesce adjacent runs belonging to the same link on one line.
def combine(same: Bool, box: L.Box, +left: U32, old: L.Box, tail: List<&2,L.Box>) -> List<&2,L.Box>:
  match same:
    case False{}: box <> old <> tail
    case True{}:
      L.Box{id,url,y,w,x,h} = box
      L.Box{id,url,y,(U32.to_f32(sub(x,left)) + w : F32),left,h} <> tail

def link_box(id: U32, to: String, +x: U32, +y: U32, +w: U32, +h: U32, xs: List<&2,L.Box>) -> List<&2,L.Box>:
  match id xs:
    case 0 rest: rest
    case +n L.Box{+other,url,+t,span,+left,+height} <> +rest:
      same = U32.is_eq(n,other) && U32.is_eq(t,y) && U32.is_eq(height,h)
      +box : L.Box = L.Box{n,D.Web{to},y,U32.to_f32(w),x,h}
      combine(same,box,left,L.Box{other,url,t,span,left,height},rest)
    case n Nil{}: [L.Box{n,D.Web{to},y,U32.to_f32(w),x,h}]

def rounded(x: F32) -> U32:
  F32.to_u32(F32.round(x))

def label(image: Bool, text: String, w: U32, h: U32) -> String:
  match image:
    case False{}: text
    case True{}: String.take(text,U32.to_nat((w / U32.max(h,1) : U32)))

def part(p: I.Part, sc: Scene, origin: U32, base: U32, paper: U32) -> Scene:
  I.Part{I.Ink{serial,+font,fg,+bg,under,+id,to,+src,+up,down,bold},+offset,len,ws} = p
  Scene{Pen{end,after,+lines,links,n,+marks,+fills},+slots} = sc
  +x = (origin + rounded(offset) : U32)
  +w = U32.max(1,sub(rounded((offset + len : F32)),rounded(offset)))
  +y = sub(base,up)
  +h = (up + down : U32)
  +word = String.join(List.reverse(&2,String,ws)," ")
  +pic = Bool.not(String.is_empty(src))
  +show = Bool.not(pic) || ((h >= F.height(font)) && (w >= F.height(font)) : U32)
  text = label(pic,word,w,F.height(font))
  row : F.Line = F.Line{y,font,text}
  mark : Mark = Mark{y,F.height(font),x,U32.to_f32(w),fg,under,id,bold}
  boxes = link_box(id,to,x,y,w,h,links)
  paint = Bool.pick(List<&2,Fill>,pic || Bool.not(U32.is_eq(bg,paper)),Fill{x,y,w,h,bg} <> fills,fills)
  images = Bool.pick(List<&2,T.Slot>,pic,T.Slot{T.Asset{src,w,h,bg},x,y} <> slots,slots)
  pen : Pen = Pen{end,after,Bool.pick(List<&2,F.Line>,show,row <> lines,lines),boxes,U32.max(id,n),
    Bool.pick(List<&2,Mark>,show,mark <> marks,marks),paint}
  Scene{pen,images}

def parts(xs: List<&2,I.Part>, sc: Scene, +x: U32, +y: U32, +bg: U32) -> Scene:
  match xs:
    case Nil{}: sc
    case p <> rest: parts(rest,part(p,sc,x,y,bg),x,y,bg)

def compose(xs: List<&2,I.Row>, sc: Scene, +x: U32, +y: U32, +w: U32, +a: U32, +bg: U32) -> Scene:
  match xs:
    case Nil{}: sc
    case I.Row{up,down,used,rev} <> rest:
      +base = (y + up : U32)
      origin = (x + align(a,sub(w,rounded(used))) : U32)
      here = parts(List.reverse(&2,I.Part,rev),sc,origin,base,bg)
      compose(rest,here,x,(base + down : U32),w,a,bg)

def height_of(xs: List<&2,I.Row>) -> U32:
  match xs:
    case Nil{}: 0
    case I.Row{a,b,u,rev} <> rest: (a + b + height_of(rest) : U32)

def paragraph(sc: Scene, +s: S.Style, col: Column, spans: List<&2,C.Span>, fs: F.Fonts, vh: U32, paper: U32) -> Scene:
  Scene{Pen{y,prev,lines,boxes,+n,marks,+fills},images} = sc
  S.Style{fg,+bg,z,line,bold,a,u,hide,t,r,b,l,i,j,k,o,css,m} = s
  Column{x,+w,left,outer,+pt,pb,before,after} = col
  +start = (y + U32.max(prev,before) : U32)
  +rows = I.layout(spans,s,fs,w,vh,n)
  +h = (pt + height_of(rows) + pb : U32)
  behind = Bool.pick(List<&2,Fill>,U32.is_eq(bg,paper),fills,Fill{left,start,outer,h,bg} <> fills)
  pen : Pen = Pen{(start + h : U32),after,lines,boxes,n,marks,behind}
  compose(rows,Scene{pen,images},x,(start + pt : U32),w,a,bg)

def content(node: C.Block, subitems: List<&2,Piece>, +t: X.Track, fs: F.Fonts, vh: U32, +id: U32) -> Scene:
  match node:
    case C.Paragraph{s,spans}:
      X.Track{axis,wr,j,a,r,c,+w,h,bg} = t
      paragraph(Scene{blank(id),[]},s,Column{0,w,0,w,0,0,0,0},spans,fs,vh,bg)
    case C.Group{s,opt,children}:
      X.Track{axis,wr,j,a,r,c,w,h,bg} = t
      arrange(X.row(axis),t,subitems,id)
    case C.Block{s,D.TextBlock{A.Block{role,text}}}:
      X.Track{axis,wr,j,a,r,c,+w,h,bg} = t
      Scene{write(blank(id),s,Column{0,w,0,w,0,0,0,0},fs,text,D.Index{},0,bg),[]}
    case C.Block{s,D.Anchor{to,text}}:
      X.Track{axis,wr,j,a,r,c,+w,h,bg} = t
      Scene{write(blank(id),s,Column{0,w,0,w,0,0,0,0},fs,text,to,(id + 1 : U32),bg),[]}
    case C.Picture{s,url,aw,ah,to,alt}:
      X.Track{axis,wr,j,a,r,c,+w,h,bg} = t
      +out = reserve(blank(id),s,Column{0,w,0,w,0,0,0,0},fs,url,aw,ah,to,alt)
      Scene{pen(out),[slot(out)]}

def pieces(fuel: Nat, xs: List<&2,X.Box>, +fs: F.Fonts, +vh: U32, +id: U32) -> List<&2,Piece>:
  match fuel xs:
    case 0n _: []
    case _ Nil{}: []
    case 1n++n +box <> rest:
      X.Box{X.Item{+node,X.Edges{mt,mr,mb,ml,pt,pr,pb,pl},base,cap,+h,g,s,a,f,dx,dy},x,w,start} = box
      input = X.track(node,w,h,vh)
      +plan = Table.plan(O.role(X.options(node)),C.style_of(node),input,X.children(node),fs,vh)
      track = Table.track(plan)
      nested = pieces(n,Table.boxes(plan),fs,vh,id)
      +sc = content(node,nested,track,fs,vh,id)
      hgt = (pt + U32.max(h,length(sc)) + pb : U32)
      Piece{box,sc,hgt} <> pieces(n,rest,fs,vh,count(sc))

def insert(xs: List<&2,Piece>, +sc: Scene, x: U32, bg: U32) -> Scene:
  match xs:
    case Nil{}: sc
    case +p <> rest:
      Piece{X.Box{X.Item{b,X.Edges{mt,r,mb,l,i,j,k,o},base,cap,ht,g,s,a,f,dx,dy},left,w,start},c,+h} = p
      Scene{Pen{y,prev,ls,bs,id,ms,fs},imgs} = sc
      +top = (y + U32.max(mt,prev) : U32)
      paste(sc,p,(x + left : U32),top,h,(top + h : U32),mb,bg,True{})


def flow(xs: List<&2,C.Block>, +fs: F.Fonts, +x: U32, +w: U32, +vh: U32, +bg: U32, tail: U32, +p: Pen, images: List<&2,T.Slot>) -> L.Layout & Canvas:
  match xs:
    case Nil{}:
      Pen{y,margin,lines,links,n,marks,fills} = p
      page : F.Page = F.Page{0,(y + margin + tail : U32),List.reverse(&2,F.Line,lines)}
      (L.Layout{page,links,n},Styled{bg,List.reverse(&2,Mark,marks),fills,List.reverse(&2,T.Slot,images)})
    case C.Paragraph{+s,spans} <> rest:
      +placed = paragraph(Scene{p,images},s,column(s,x,w,vh),spans,fs,vh,bg)
      flow(rest,fs,x,w,vh,bg,tail,scene_pen(placed),scene_images(placed))
    case C.Group{s,opt,children} <> rest:
      track : X.Track = X.Track{0,0,0,0,0,0,w,0,bg}
      +prev : Scene = Scene{p,images}
      work = X.arrange(track,[C.Group{s,opt,children}],fs,vh)
      +placed = insert(pieces(512n,work,fs,vh,count(prev)),prev,x,bg)
      flow(rest,fs,x,w,vh,bg,tail,scene_pen(placed),scene_images(placed))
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

def variant(v: C.Variant, fs: F.Fonts, w: U32, +h: U32) -> L.Layout & Canvas:
  C.Variant{lo,+style,blocks} = v
  article(style,column(style,0,w,h),blocks,fs,h)

def build(doc: C.Document, fs: F.Fonts, +w: U32, +h: U32) -> L.Layout & Canvas:
  match doc:
    case C.Adaptive{v,vs}:
      variant(C.choose(vs,v,w),fs,w,h)
    case C.Reader{items}: (L.build(items,fs,w),Default{})
    case C.Styled{+s,blocks}: article(s,column(s,0,w,h),blocks,fs,h)
