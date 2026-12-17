import Base
import ./Regions.bend as Regions
import ./WebLayout.bend as W
import ../navigation/Layout.bend as L
import ../navigation/Controls.bend as C
import ../navigation/Paint.bend as P
import ../navigation/Toolbar.bend as T
import ../reader/Paint.bend as R
import ../reader/Flow.bend as F
import ../../../UniiBots/native/window/Draw.bend as D
import ../../../UniiBots/native/window/Web.bend as Web

def color(+rgb: U32) -> Web.Col:
  Web.Col{W.channel(rgb,65536),W.channel(rgb,256),W.channel(rgb,1),1.0}

def fills(xs: List<&2,W.Fill>, +lo: U32, +hi: U32, +u: F32, tail: D.Prims) -> D.Prims:
  match xs:
    case Nil{}: tail
    case W.Texture{k,x,y,w,h,a,b} <> rest: fills(rest,lo,hi,u,tail)
    case W.Fill{x,+y,w,h,c} <> rest:
      +more = fills(rest,lo,hi,u,tail)
      +a = U32.max(y,lo)
      +b = U32.min((y + h : U32),hi)
      top = U32.to_f32((L.bar() + a - lo : U32))
      box = T.box(U32.to_f32(x),top,U32.to_f32(w),U32.to_f32(W.sub(b,a)),0.0,color(c),u,more)
      Bool.pick(D.Prims,(a < b : U32),box,more)

def decoration(line: U32, +link: U32, m: C.Model, x: U32, y: U32, height: U32, w: F32, fg: U32,
  +u: F32, +tail: D.Prims) -> D.Prims:
  +hot = Bool.not(U32.is_zero(link)) && P.mark(link,m)
  +active = hot || U32.is_eq(line,1)
  +base = U32.to_f32((y + height - 3 : U32))
  +ink = T.box(U32.to_f32(x),base,w,Bool.pick(F32,hot,2.0,1.0),0.0,color(fg),u,tail)
  Bool.pick(D.Prims,active && (base >= 52.0 : F32),ink,tail)

def mark(line: U32, link: U32, m: C.Model, x: U32, y: U32, height: U32, w: F32, fg: U32,
  u: F32, tail: D.Prims) -> D.Prims:
  match line link:
    case 0 0: tail
    case l id: decoration(l,id,m,x,y,height,w,fg,u,tail)

# Repeated labels can use the same coverage at different positions.
# The layout has one pair of faces, and scale is fixed for this frame.
# Decorations and links are applied separately by place.
type Label is Data:
  Label{text: String, size: F32, height: U32, color: U32, bold: U32}

def label(st: F.Style, mark: W.Mark, text: String) -> Label:
  F.Style{font,size,height,gap,r,g,b} = st
  W.Mark{y,h,x,w,fg,l,id,bold} = mark
  Label{text,size,height,fg,bold}

def equal(a: Label, b: Label) -> Bool:
  Label{s,z,h,c,bold} = a
  Label{t,v,k,d,weight} = b
  U32.is_eq(c,d) && U32.is_eq(bold,weight) && U32.is_eq(h,k) && F32.is_eq(z,v) && String.eq(s,t)

# Look ahead only a few lines. Refer only to visible entries, which
# are guaranteed to be in the tail when this line is assembled.
def nearby(n: Nat, xs: List<&2,F.Line>, ms: List<&2,W.Mark>, +lo: U32, +hi: U32,
  +key: Label, +index: U32, found: Bool) -> U32:
  match n xs ms found:
    case _ _ _ True{}: index
    case 1n+m F.Line{+y,+st,s} <> rest mark <> tail False{}:
      hit = ((y < hi) && (y + F.height(st) > lo) : U32)
      nearby(m,rest,tail,lo,hi,key,(index + 1 : U32),hit && equal(key,label(st,mark,s)))
    case _ _ _ _: 0

type Work is Data:
  Skip{}
  Paint{ink: D.Prims}
  Copy{source: U32, style: F.Style, text: String, scale: U32}

def source(n: U32, +index: U32, st: F.Style, s: String, u: U32, old: List<&2,R.Run>) -> Work:
  match n:
    case 0: Paint{R.resolve(R.find(old,index),st,s,u)}
    case key: Copy{key,st,s,u}

def work(hit: Bool, +index: U32, +st: F.Style, +s: String, mark: W.Mark, u: U32, old: List<&2,R.Run>,
  xs: List<&2,F.Line>, ms: List<&2,W.Mark>, lo: U32, hi: U32) -> Work:
  match hit:
    case False{}: Skip{}
    case True{}:
      next = nearby(6n,xs,ms,lo,hi,label(st,mark,s),index,False{})
      source(next,index,st,s,u,old)

def attach(job: Work, index: U32, +rest: List<&2,R.Run>) -> List<&2,R.Run>:
  match job:
    case Skip{}: rest
    case Paint{ink}: R.Run{index,ink} <> rest
    case Copy{key,st,s,u}: R.Run{index,R.resolve(R.find(rest,key),st,s,u)} <> rest

# Siblings can share y, and later siblings may sit above earlier lines.
# Index within this layout is stable until reflow invalidates the cache.
def prepare(xs: List<&2,F.Line>, ms: List<&2,W.Mark>, +lo: U32, +hi: U32, +u: U32, +old: List<&2,R.Run>, +index: U32) -> List<&2,R.Run>:
  match xs ms:
    case F.Line{+y,+st,s} <> +rest mark <> +tail:
      hit = ((y < hi) && (y + F.height(st) > lo) : U32)
      line more = work(hit,index,st,s,mark,u,old,rest,tail,lo,hi)
        prepare(rest,tail,lo,hi,u,old,(index + 1 : U32))
      attach(line,index,more)
    case _ _: []

# Runs are ordered by layout index even when table cells are out of y
# order. Consume each old entry once, including lines leaving the viewport.
type Cursor is Data:
  Hidden{left: List<&2,R.Run>}
  Kept{ink: D.Prims, left: List<&2,R.Run>}
  Fresh{left: List<&2,R.Run>}

def cursor(hit: Bool, +index: U32, +old: List<&2,R.Run>) -> Cursor:
  match old:
    case Nil{}: Bool.pick(Cursor,hit,Fresh{[]},Hidden{[]})
    case R.Run{id,ink} <> +rest:
      +same = U32.is_eq(index,id)
      visible = Bool.pick(Cursor,same,Kept{ink,rest},Fresh{old})
      Bool.pick(Cursor,hit,visible,Hidden{Bool.pick(List<&2,R.Run>,same,rest,old)})

def seek(xs: List<&2,F.Line>, old: List<&2,R.Run>, lo: U32, hi: U32, index: U32) -> Cursor:
  match xs:
    case Nil{}: Hidden{[]}
    case F.Line{+y,st,s} <> rest: cursor(((y < hi) && (y + F.height(st) > lo) : U32),index,old)

# Only a newly visible line needs a parallel glyph job. Keep lookahead
# for repeated labels on a miss and the original parallel first paint.
def resume(xs: List<&2,F.Line>, ms: List<&2,W.Mark>, +lo: U32, +hi: U32, +u: U32,
  cur: Cursor, +index: U32) -> List<&2,R.Run>:
  match xs ms cur:
    case _ <> +rest _ <> tail Hidden{left}:
      +next = (index + 1 : U32)
      resume(rest,tail,lo,hi,u,seek(rest,left,lo,hi,next),next)
    case _ <> +rest _ <> tail Kept{ink,left}:
      +next = (index + 1 : U32)
      R.Run{index,ink} <> resume(rest,tail,lo,hi,u,seek(rest,left,lo,hi,next),next)
    case F.Line{y,st,s} <> +rest mark <> +tail Fresh{left}:
      +next = (index + 1 : U32)
      line more = work(True{},index,st,s,mark,u,[],rest,tail,lo,hi)
        resume(rest,tail,lo,hi,u,seek(rest,left,lo,hi,next),next)
      attach(line,index,more)
    case _ _ _: []

def cached(paper: W.Paper, +lines: List<&2,F.Line>, +lo: U32, +hi: U32, u: U32, old: List<&2,R.Run>) -> List<&2,R.Run>:
  match paper old:
    case W.Paper{d,W.Default{},g} prev: R.prepare(lines,lo,hi,u,prev)
    case W.Paper{d,W.Styled{c,m,f,p},g} Nil{}: prepare(lines,m,lo,hi,u,[],0)
    case W.Paper{d,W.Styled{c,m,f,p},g} prev: resume(lines,m,lo,hi,u,seek(lines,prev,lo,hi,0),0)

def within(xs: List<&2,W.Mark>, +lo: U32, +hi: U32) -> List<&2,W.Mark>:
  match xs:
    case W.Mark{+y,+h,x,w,fg,l,i,bold} <> rest:
      +more = within(rest,lo,hi)
      Bool.pick(List<&2,W.Mark>,((y < hi) && (y + h > lo) : U32),W.Mark{y,h,x,w,fg,l,i,bold} <> more,more)
    case Nil{}: []

def place(rows: List<&2,R.Run>, marks: List<&2,W.Mark>, +m: C.Model, +top: U32, +u: U32,
  +w: U32, +h: U32, bg: D.Prims) -> D.Prims:
  match rows marks:
    case R.Run{key,ink} <> rest W.Mark{+y,height,+x,width,fg,l,i,bold} <> tail:
      more = place(rest,tail,m,top,u,w,h,bg)
      dy = (1024 + (L.bar() + y) * u - top * u : U32)
      under = mark(l,i,m,x,(L.bar() + y - top : U32),height,width,fg,U32.to_f32(u),more)
      D.Prims.move(ink,0.0,0.0,(1024 + x * u : U32),dy,1.0,1024,(1024 + L.bar() * u : U32),
        (1024 + w : U32),(1024 + h : U32),under)
    case _ _: bg

def background(rgb: U32, boxes: List<&2,W.Fill>, top: U32, hi: U32, u: U32, w: U32, h: U32) -> D.Prims:
  paper = T.box(0.0,0.0,U32.to_f32(w),U32.to_f32(h),0.0,color(rgb),1.0,D.PNil{})
  fills(boxes,top,hi,U32.to_f32(u),paper)

def content(paper: W.Paper, runs: List<&2,R.Run>, +m: C.Model, +top: U32, +hi: U32, +u: U32,
  +w: U32, +h: U32, +x: U32, len: U32, links: List<&2,L.Box>) -> D.Prims:
  match paper:
    case W.Paper{d,W.Default{},g}:
      +scale = U32.to_f32(u)
      bg = P.background(w,h,scale,top,P.height(h,u),len)
      under = P.decorate(links,m,U32.to_f32(x),top,scale,bg)
      P.ink(runs,x,top,u,w,h,under)
    case W.Paper{d,W.Styled{rgb,marks,boxes,slots},g}:
      bg = background(rgb,boxes,top,hi,u,w,h)
      place(runs,within(marks,top,hi),m,top,u,w,h,bg)

# Keep the cached masks in local coordinates until a region needs them.
def lines(rows: List<&2,R.Run>, marks: List<&2,W.Mark>, +m: C.Model, +top: U32, +u: U32,
  bg: Regions.Index) -> Regions.Index:
  match rows marks:
    case R.Run{key,ink} <> rest W.Mark{+y,height,+x,width,fg,l,i,bold} <> tail:
      more = lines(rest,tail,m,top,u,bg)
      +base = (L.bar() + y - top : U32)
      under = mark(l,i,m,x,base,height,width,fg,U32.to_f32(u),D.PNil{})
      at : Regions.Origin = Regions.At{(x * u : U32),(base * u : U32),(1024 + L.bar() * u : U32)}
      Regions.layer(ink,at,Regions.over(under,more))
    case _ _: bg

def indexed(paper: W.Paper, runs: List<&2,R.Run>, m: C.Model, +top: U32, +hi: U32, +u: U32,
  w: U32, h: U32, x: U32, len: U32, links: List<&2,L.Box>) -> Regions.Index:
  match paper:
    case W.Paper{d,W.Styled{rgb,marks,boxes,slots},g}:
      bg = background(rgb,boxes,top,hi,u,w,h)
      lines(runs,within(marks,top,hi),m,top,u,Regions.build(bg))
    case plain: Regions.build(content(plain,runs,m,top,hi,u,w,h,x,len,links))
