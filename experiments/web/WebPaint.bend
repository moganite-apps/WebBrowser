import Base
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

# Siblings can share y, and later siblings may sit above earlier lines.
# Index within this layout is stable until reflow invalidates the cache.
def prepare(xs: List<&2,F.Line>, +lo: U32, +hi: U32, +u: U32, +old: List<&2,R.Run>, +index: U32) -> List<&2,R.Run>:
  match xs:
    case Nil{}: []
    case F.Line{+y,+st,s} <> rest:
      hit = ((y < hi) && (y + F.height(st) > lo) : U32)
      line tail = R.visible(hit,index,st,s,u,old)
        prepare(rest,lo,hi,u,old,(index + 1 : U32))
      List.append(&2,R.Run,line,tail)

def cached(paper: W.Paper, lines: List<&2,F.Line>, lo: U32, hi: U32, u: U32, old: List<&2,R.Run>) -> List<&2,R.Run>:
  match paper:
    case W.Paper{d,W.Default{},g}: R.prepare(lines,lo,hi,u,old)
    case W.Paper{d,W.Styled{c,m,f,p},g}: prepare(lines,lo,hi,u,old,0)

def within(xs: List<&2,W.Mark>, +lo: U32, +hi: U32) -> List<&2,W.Mark>:
  match xs:
    case W.Mark{+y,+h,x,w,fg,l,i} <> rest:
      +more = within(rest,lo,hi)
      Bool.pick(List<&2,W.Mark>,((y < hi) && (y + h > lo) : U32),W.Mark{y,h,x,w,fg,l,i} <> more,more)
    case Nil{}: []

def place(rows: List<&2,R.Run>, marks: List<&2,W.Mark>, +m: C.Model, +top: U32, +u: U32,
  +w: U32, +h: U32, bg: D.Prims) -> D.Prims:
  match rows marks:
    case R.Run{key,ink} <> rest W.Mark{+y,height,+x,width,fg,l,i} <> tail:
      more = place(rest,tail,m,top,u,w,h,bg)
      dy = (1024 + (L.bar() + y) * u - top * u : U32)
      under = mark(l,i,m,x,(L.bar() + y - top : U32),height,width,fg,U32.to_f32(u),more)
      D.Prims.move(ink,0.0,0.0,(1024 + x * u : U32),dy,1.0,1024,(1024 + L.bar() * u : U32),
        (1024 + w : U32),(1024 + h : U32),under)
    case _ _: bg

def content(paper: W.Paper, runs: List<&2,R.Run>, +m: C.Model, +top: U32, +hi: U32, +u: U32,
  +w: U32, +h: U32, +x: U32, len: U32, links: List<&2,L.Box>) -> D.Prims:
  match paper:
    case W.Paper{d,W.Default{},g}:
      +scale = U32.to_f32(u)
      bg = P.background(w,h,scale,top,P.height(h,u),len)
      under = P.decorate(links,m,U32.to_f32(x),top,scale,bg)
      P.ink(runs,x,top,u,w,h,under)
    case W.Paper{d,W.Styled{rgb,marks,boxes,slots},g}:
      +scale = U32.to_f32(u)
      paper = T.box(0.0,0.0,U32.to_f32(w),U32.to_f32(h),0.0,color(rgb),1.0,D.PNil{})
      bg = fills(boxes,top,hi,scale,paper)
      place(runs,within(marks,top,hi),m,top,u,w,h,bg)
