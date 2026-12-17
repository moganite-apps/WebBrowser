# Resolve a formatting context at layout time. Keep the document in source
# order even when visual positions are reversed, including links and images.
import Base
import ./Content.bend as C
import ./FlexStyle.bend as X
import ./Style.bend as S
import ./Values.bend as V
import ../reader/Flow.bend as F
import ../reader/Article.bend as A
import ../navigation/Pages.bend as D
import ../../../UniiBots/native/window/Font.bend as Font

type Track is Data:
  Track{axis: U32, wrap: U32, justify: U32, align: U32, rows: U32, cols: U32, width: U32, height: U32, bg: U32}

type Edges is Data:
  Edges{mt: U32, mr: U32, mb: U32, ml: U32, pt: U32, pr: U32, pb: U32, pl: U32}

type Item is Data:
  Item{node: C.Block, edges: Edges, base: U32, cap: U32, height: U32, grow: U32,
    shrink: U32, align: U32, autos: U32, dx: U32, dy: U32}

type Box is Data:
  Box{item: Item, x: U32, width: U32, first: Bool}

def sub(a: U32, +b: U32) -> U32:
  (U32.max(a,b) - b : U32)

def channel(+rgb: U32, div: U32) -> F32:
  (U32.to_f32(((rgb / div) % 256 : U32)) / 255.0 : F32)

def font(s: S.Style, fs: F.Fonts) -> F.Style:
  S.Style{+fg,bg,+z,line,bold,align,under,hide,t,r,b,l,i,j,k,o,w,m} = s
  F.Fonts{normal,strong} = fs
  +height = U32.min(240,U32.max(z,V.pixels(line,z,z,z)))
  F.Style{Bool.pick(Font.Face,U32.is_eq(bold,1),strong,normal),U32.to_f32(z),height,0,
    channel(fg,65536),channel(fg,256),channel(fg,1)}

def options(node: C.Block) -> X.Options:
  match node:
    case C.Group{s,o,xs}: o
    case _: X.defaults()

def children(node: C.Block) -> List<&2,C.Block>:
  match node:
    case C.Group{s,o,xs}: xs
    case _: []

def row(+axis: U32) -> Bool:
  ((axis > 0) && (axis <= 2) : U32)

def context(style: S.Style, opt: X.Options, +width: U32, height: U32, +vh: U32) -> Track:
  S.Style{fg,bg,+z,line,bold,a,u,hide,t,r,b,l,i,j,k,o,w,m} = style
  X.Options{+axis,wrap,justify,align,rows,cols,g,s,base,self,h,box,x,y,kind,layer} = opt
  +plain = U32.is_zero(axis)
  Track{axis,wrap,Bool.pick(U32,plain,0,justify),Bool.pick(U32,plain,0,align),
    Bool.pick(U32,plain,0,U32.min(2048,V.pixels(rows,z,width,vh))),U32.min(2048,V.pixels(cols,z,width,vh)),width,height,bg}

def track(+node: C.Block, w: U32, h: U32, vh: U32) -> Track:
  context(C.style_of(node),options(node),w,h,vh)

def offset(+code: U32, em: U32, basis: U32, h: U32) -> U32:
  +minus = (code >= 7000000 : U32)
  n = V.pixels((code % 7000000 : U32),em,basis,h)
  (Bool.to_u32(minus) * 65536 + U32.min(n,2048) : U32)

def shift(+x: U32, +v: U32) -> U32:
  Bool.pick(U32,(v < 65536 : U32),(x + v : U32),(x - v % 65536 : U32))

def size(+code: U32, em: U32, part: U32, vh: U32, fallback: U32, inset: U32) -> U32:
  Bool.pick(U32,U32.is_eq(code,6000000),fallback,sub(U32.min(8192,V.pixels(code,em,part,vh)),inset))

def text_width(st: F.Style, s: String) -> U32:
  F32.to_u32(F32.ceil(F.measure(st,s)))

type Dims is Data:
  Dims{width: U32, height: U32}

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

def picture(style: S.Style, aw: U32, ah: U32, +w: U32, +vh: U32) -> Dims:
  S.Style{fg,bg,+z,line,bold,a,u,hide,t,r,b,l,i,j,k,o,+css,limit} = style
  room = U32.min(size(limit,z,w,vh,w,0),size(css,z,w,vh,w,0))
  dimensions(aw,ah,U32.max(1,U32.min(w,room)),css)

def run_width(src: String, +s: S.Style, text: String, a: U32, b: U32, fs: F.Fonts, w: U32, h: U32) -> U32:
  match src:
    case SNil{}: text_width(font(s,fs),text)
    case _: width(picture(s,a,b,w,h))

def inline_width(xs: List<&2,C.Span>, +fs: F.Fonts, +w: U32, +vh: U32, +used: U32, best: U32) -> U32:
  match xs:
    case Nil{}: U32.max(used,best)
    case C.Break{} <> rest: inline_width(rest,fs,w,vh,0,U32.max(used,best))
    case C.Run{+s,gap,id,to,text,src,a,b} <> rest:
      len = run_width(src,s,text,a,b,fs,w,vh)
      space = Bool.pick(U32,gap && (used > 0 : U32),text_width(font(s,fs)," "),0)
      inline_width(rest,fs,w,vh,(used + space + len : U32),best)

# Natural widths are needed for auto bases. No glyph rasterization here.
def natural(n: Nat, xs: List<&2,C.Block>, +fs: F.Fonts, +w: U32, +vh: U32, +horizontal: Bool) -> U32:
  match n xs:
    case 0n _: 0
    case _ Nil{}: 0
    case 1n++k C.Block{s,D.TextBlock{A.Block{r,t}}} <> rest:
      +v = text_width(font(s,fs),t)
      +more = natural(k,rest,fs,w,vh,horizontal)
      Bool.pick(U32,horizontal,(v + more : U32),U32.max(v,more))
    case 1n++k C.Block{s,D.Anchor{r,t}} <> rest:
      +v = text_width(font(s,fs),t)
      +more = natural(k,rest,fs,w,vh,horizontal)
      Bool.pick(U32,horizontal,(v + more : U32),U32.max(v,more))
    case 1n++k C.Paragraph{s,spans} <> rest:
      +v = inline_width(spans,fs,w,vh,0,0)
      +more = natural(k,rest,fs,w,vh,horizontal)
      Bool.pick(U32,horizontal,(v + more : U32),U32.max(v,more))
    case 1n++k C.Picture{s,src,+aw,ah,to,alt} <> rest:
      +v = Bool.pick(U32,U32.is_zero(aw),160,U32.min(384,aw))
      +more = natural(k,rest,fs,w,vh,horizontal)
      Bool.pick(U32,horizontal,(v + more : U32),U32.max(v,more))
    case 1n++k C.Group{s,opt,items} <> rest:
      S.Style{fg,bg,+z,line,bold,a,u,hide,t,r,b,l,i,j,m,o,css,limit} = s
      X.Options{d,wr,ju,al,rg,cg,g,sh,bs,sa,h,box,x,y,kind,layer} = opt
      content = natural(k,items,fs,w,vh,row(d))
      +v = (size(css,z,w,vh,content,0) + V.pixels(j,z,w,vh) + V.pixels(o,z,w,vh) : U32)
      +more = natural(k,rest,fs,w,vh,horizontal)
      Bool.pick(U32,horizontal,(v + more : U32),U32.max(v,more))

def wanted(need: Bool, node: C.Block, fs: F.Fonts, +w: U32, h: U32) -> U32:
  match need node:
    case False{} _: w
    case True{} C.Group{s,X.Options{d,wr,j,a,r,c,g,sh,bs,sa,ht,b,x,y,kind,layer},items}:
      U32.min(w,natural(256n,items,fs,w,h,row(d)))
    case True{} v: U32.min(w,natural(256n,[v],fs,w,h,False{}))

def edge(code: U32, em: U32, w: U32, h: U32) -> U32:
  U32.min(2048,V.pixels(code,em,w,h))

def measure(+node: C.Block, style: S.Style, opt: X.Options, t: Track, fs: F.Fonts, +vh: U32) -> Item:
  S.Style{fg,bg,+z,line,bold,a,u,hide,mt,+mr,mb,+ml,pt,pr,pb,pl,+css,limit} = style
  X.Options{d,wr,j,ca,r,c,g,sh,+basis,+self,ht,+border,x,y,kind,layer} = opt
  Track{+dir,wrap,jus,al,rg,cg,+w,h,paper} = t
  +side = row(dir)
  +align = Bool.pick(U32,U32.is_eq(self,4),al,self)
  +l = edge(ml,z,w,vh)
  +rgt = edge(mr,z,w,vh)
  +left = edge(pl,z,w,vh)
  +right = edge(pr,z,w,vh)
  +top = edge(pt,z,w,vh)
  +bot = edge(pb,z,w,vh)
  +room = sub(w,(l + rgt + left + right : U32))
  +inset = (border * (left + right) : U32)
  +cap = size(limit,z,w,vh,8192,inset)
  +code = Bool.pick(U32,side && Bool.not(U32.is_eq(basis,6000000)),basis,css)
  shrink_fit = side || ((dir >= 3) && (align > 0) : U32)
  auto = wanted(shrink_fit && U32.is_eq(code,6000000),node,fs,room,vh)
  width = U32.min(cap,size(code,z,w,vh,auto,inset))
  height = size(ht,z,h,vh,0,(border * (top + bot) : U32))
  flags = (Bool.to_u32(U32.is_eq(ml,6000000)) + 2 * Bool.to_u32(U32.is_eq(mr,6000000)) : U32)
  ed : Edges = Edges{edge(mt,z,w,vh),rgt,edge(mb,z,w,vh),l,top,right,bot,left}
  Item{node,ed,width,cap,height,g,sh,align,flags,offset(x,z,w,vh),offset(y,z,vh,vh)}

def items(xs: List<&2,C.Block>, +t: Track, +fs: F.Fonts, +vh: U32) -> List<&2,Item>:
  match xs:
    case Nil{}: []
    case +v <> tail: measure(v,C.style_of(v),options(v),t,fs,vh) <> items(tail,t,fs,vh)

# The offset at item i includes its share of all preceding alignment
# space. Rounding cumulative shares avoids losing pixels between siblings.
def distribute(j: U32, +free: U32, +i: U32, +count: U32) -> U32:
  match j:
    case 2: (free / 2 : U32)
    case 3: free
    case 4: (free * i / U32.max(1,sub(count,1)) : U32)
    case 5: (free * (2 * i + 1) / (2 * U32.max(1,count)) : U32)
    case 6: (free * (i + 1) / (count + 1) : U32)
    case _: 0

def outer(m: Item) -> U32:
  Item{b,Edges{t,r,y,l,pt,pr,pb,pl},v,cap,h,g,s,a,auto,x,d} = m
  (v + l + r + pl + pr : U32)

type Band is Data:
  Band{members: List<&2,Item>, count: U32, used: U32, grow: F32, shrink: F32, autos: U32}

def empty() -> Band:
  Band{[],0,0,0.0,0.0,0}

def add(+b: Band, +m: Item, gap: U32) -> Band:
  Band{xs,+n,u,up,down,autos} = b
  Item{v,e,w,c,h,g,s,a,+flags,x,y} = m
  grow = U32.to_f32(g)
  shrink = (U32.to_f32(w) * U32.to_f32(s) : F32)
  +sep = Bool.pick(U32,U32.is_zero(n),0,gap)
  Band{m <> xs,(n + 1 : U32),(u + outer(m) + sep : U32),(up + grow : F32),
    (down + shrink : F32),(autos + flags % 2 + flags / 2 : U32)}

def used(b: Band) -> U32:
  Band{xs,n,u,g,s,k} = b
  u

def bands(xs: List<&2,Item>, +t: Track, +b: Band) -> List<&2,Band>:
  match xs:
    case Nil{}: [b]
    case +m <> rest:
      Track{dir,wr,j,a,rg,gap,width,h,bg} = t
      Band{ys,count,u,g,s,k} = b
      +joined = add(b,m,gap)
      +wrap = ((wr > 0) && (count > 0) && (used(joined) > width) : U32)
      +more = bands(rest,t,Bool.pick(Band,wrap,add(empty(),m,0),joined))
      Bool.pick(List<&2,Band>,wrap,b <> more,more)

def share(total: U32, part: F32, sum: F32) -> U32:
  F32.to_u32(F32.round((U32.to_f32(total) * part / F32.max(1.0,sum) : F32)))

def across(xs: List<&2,Item>, +t: Track, +count: U32, +up: U32, +down: U32, +grow: F32,
  +shrink: F32, +free: U32, +autos: U32, +x: U32, +i: U32) -> List<&2,Box>:
  match xs:
    case Nil{}: []
    case +m <> tail:
      Item{v,Edges{mt,mr,mb,ml,pt,pr,pb,pl},+base,cap,ht,g,s,a,+flags,dx,dy} = m
      Track{dir,wr,j,al,rg,gap,+width,h,bg} = t
      +wg = U32.to_f32(g)
      +ws = (U32.to_f32(s) * U32.to_f32(base) : F32)
      +extra = share(up,wg,grow)
      +less = share(down,ws,shrink)
      +span = U32.min(cap,sub((base + extra : U32),less))
      +margin = (free / U32.max(autos,1) : U32)
      +l = (ml + margin * (flags % 2) : U32)
      +r = (mr + margin * (flags / 2) : U32)
      +outer = (span + pl + pr + l + r : U32)
      +at = (x + distribute(j,Bool.pick(U32,U32.is_zero(autos),free,0),i,count) : U32)
      pos = Bool.pick(U32,U32.is_eq(dir,2),sub(width,(at + outer : U32)),at)
      box : Box = Box{m,(pos + l : U32),U32.max(1,span),U32.is_zero(i)}
      box <> across(tail,t,count,sub(up,extra),sub(down,less),F32.max(0.0,(grow - wg : F32)),
        F32.max(0.0,(shrink - ws : F32)),free,autos,(x + outer + gap : U32),(i + 1 : U32))

def rows(xs: List<&2,Band>, +t: Track) -> List<&2,Box>:
  match xs:
    case Nil{}: []
    case Band{rev,n,+used,+g,s,autos} <> rest:
      Track{d,wr,j,al,rg,cg,+width,h,bg} = t
      +room = sub(width,used)
      +up = share(room,F32.min(100.0,g),100.0)
      here = across(List.reverse(&2,Item,rev),t,n,up,sub(used,width),g,s,sub(room,up),autos,0,0)
      List.append(&2,Box,here,rows(rest,t))

def stack(xs: List<&2,Item>, +width: U32) -> List<&2,Box>:
  match xs:
    case Nil{}: []
    case +m <> rest:
      Item{b,Edges{mt,r,mb,+l,pt,pr,pb,pl},+span,c,h,g,s,a,+f,x,y} = m
      +free = sub(width,(span + l + r + pl + pr : U32))
      +auto = Bool.pick(U32,U32.is_eq(f,3),2,Bool.pick(U32,U32.is_eq(f,1),3,1))
      offset = distribute(Bool.pick(U32,U32.is_zero(f),a,auto),free,0,1)
      Box{m,(l + offset : U32),U32.max(span,1),True{}} <> stack(rest,width)

def plan(horizontal: Bool, +t: Track, xs: List<&2,Item>) -> List<&2,Box>:
  match horizontal:
    case False{}:
      Track{dir,wr,j,a,rg,gap,w,h,bg} = t
      stack(xs,w)
    case True{}: rows(bands(xs,t,empty()),t)

def arrange(+t: Track, nodes: List<&2,C.Block>, fs: F.Fonts, vh: U32) -> List<&2,Box>:
  Track{axis,wr,j,a,rg,cg,w,h,bg} = t
  plan(row(axis),t,items(nodes,t,fs,vh))
