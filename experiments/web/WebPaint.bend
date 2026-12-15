import Base
import ./WebLayout.bend as W
import ../navigation/Layout.bend as L
import ../navigation/Controls.bend as C
import ../navigation/Paint.bend as P
import ../navigation/Toolbar.bend as T
import ../reader/Paint.bend as R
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

# Runs are ordered, keyed by document y, and limited to visible lines.
def within(xs: List<&2,W.Mark>, +lo: U32, +hi: U32, stop: Bool) -> List<&2,W.Mark>:
  match xs stop:
    case W.Mark{+y,+h,x,w,fg,l,i} <> rest False{}:
      +more = within(rest,lo,hi,(y >= hi : U32))
      Bool.pick(List<&2,W.Mark>,((y < hi) && (y + h > lo) : U32),W.Mark{y,h,x,w,fg,l,i} <> more,more)
    case _ _: []

def place(rows: List<&2,R.Run>, marks: List<&2,W.Mark>, +m: C.Model, +top: U32, +u: U32,
  +w: U32, +h: U32, bg: D.Prims) -> D.Prims:
  match rows marks:
    case R.Run{+y,ink} <> rest W.Mark{t,height,+x,width,fg,l,i} <> tail:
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
      place(runs,within(marks,top,hi,False{}),m,top,u,w,h,bg)
