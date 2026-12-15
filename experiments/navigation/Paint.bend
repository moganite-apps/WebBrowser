import Base
import ./Layout.bend as L
import ./Controls.bend as C
import ./Session.bend as S
import ./History.bend as H
import ./Toolbar.bend as T
import ./Bins.bend as B
import ../reader/Flow.bend as F
import ../reader/Paint.bend as P
import ../../../UniiBots/native/window/Draw.bend as D
import ../../../UniiBots/native/window/Web.bend as W

type Frame is Data:
  Frame{session: S.Session, image: Image}

# The third policy is for measuring the cost of switching the first frame too.
type Policy is Data:
  Original{}
  AfterOpen{}
  Always{}

# Only the native 2x path has paired startup and frame measurements.
def desktop(policy: Policy, scale: U32) -> Policy:
  Bool.pick(Policy,U32.is_eq(scale,2),policy,Original{})

def enabled(policy: Policy, first: Bool) -> Bool:
  match policy:
    case Original{}:
      False{}
    case AfterOpen{}:
      Bool.not(first)
    case Always{}:
      True{}

def height(h: U32, u: U32) -> U32:
  (U32.max((h / u : U32),(L.bar() + 1 : U32)) - L.bar() : U32)

def mark(+id: U32, +m: C.Model) -> Bool:
  C.Model{hist,hot,held,q} = m
  U32.is_eq(id,H.focus(hist)) || U32.is_eq((id + 3 : U32),hot)

def underline(+active: Bool, +x: F32, +y: F32, +w: F32, +u: F32, +tail: D.Prims) -> D.Prims:
  bg = T.box((x - 6.0 : F32),y,(w + 12.0 : F32),35.0,5.0,W.Col{0.81,0.92,0.87,1.0},u,tail)
  T.box(x,(y + 30.0 : F32),w,Bool.pick(F32,active,2.0,1.0),0.0,W.Col{0.0,0.37,0.33,1.0},u,
    Bool.pick(D.Prims,active,bg,tail))

def decorate(xs: List<&2,L.Box>, +m: C.Model, +x: F32, +top: U32, +u: F32, tail: D.Prims) -> D.Prims:
  match xs:
    case Nil{}:
      tail
    case L.Box{id,target,y,w,offset,height} <> rest:
      dy = (U32.to_f32((y + L.bar() : U32)) - U32.to_f32(top) : F32)
      underline(mark(id,m),x,dy,w,u,decorate(rest,m,x,top,u,tail))

def background(+width: U32, h: U32, +u: F32, y: U32, vh: U32, len: U32) -> D.Prims:
  paper : D.Prims = D.PBox{0.0,0.0,U32.to_f32(width),U32.to_f32(h),0.0,0.986,0.982,0.962,1.0,D.PNil{}}
  +w = (U32.to_f32(width) / u : F32)
  progress = F32.min(w,(w * U32.to_f32((y + vh : U32)) / U32.to_f32(len) : F32))
  T.box(0.0,U32.to_f32(L.bar()),progress,2.0,0.0,W.Col{0.0,0.44,0.39,1.0},u,paper)

def ink(rows: List<&2,P.Run>, +x: U32, +top: U32, +u: U32, +w: U32, +h: U32, bg: D.Prims) -> D.Prims:
  match rows:
    case Nil{}:
      bg
    case P.Run{y,ps} <> rest:
      dy = (1024 + (L.bar() + y) * u - top * u : U32)
      D.Prims.move(ps,0.0,0.0,(1024 + x * u : U32),dy,1.0,1024,(1024 + L.bar() * u : U32),
        (1024 + w : U32),(1024 + h : U32),ink(rest,x,top,u,w,h,bg))

def single(+k: Nat, ps: D.Prims, w: U32, h: U32) -> Image:
  P.pixels(D.Frame.full(B.build(k,ps,w,h),k,Pix{0}))

def raster(fast: Bool, k: Nat, ps: D.Prims, w: U32, h: U32) -> Image:
  match fast:
    case True{}:
      single(k,ps,w,h)
    case False{}:
      P.render(k,ps,w,h)

def paint(fast: Bool, p: F.Page, s: S.Session,
  cfg: S.Config, +w: U32, +h: U32) -> Frame:
  F.Page{+x,len,lines} = p
  S.Session{width,+u,+layout,sp,+m,old} = s
  S.Config{dir,fs,reuse} = cfg
  +scale = U32.to_f32(u)
  +top = C.offset(m)
  +vh = height(h,u)
  +visible = P.prepare(lines,top,(top + vh + 1 : U32),u,old)
  paper = background(w,h,scale,top,vh,len)
  under = decorate(L.links(layout),m,U32.to_f32(x),top,scale,paper)
  page = ink(visible,x,top,u,w,h,under)
  ps = T.draw(m,fs,w,scale,page)
  kept = Bool.pick(List<&2,P.Run>,U32.is_eq(u,2),visible,[])
  Frame{S.Session{width,u,layout,sp,m,kept},raster(fast,P.depth(w,h),ps,w,h)}

def redraw(fast: Bool, +s: S.Session, cfg: S.Config, w: U32, h: U32) -> Frame:
  paint(fast,L.page(S.layout(s)),s,cfg,w,h)

def draw(s: S.Session, cfg: S.Config, w: U32, h: U32) -> Frame:
  redraw(False{},s,cfg,w,h)

def image(f: Frame) -> Image:
  Frame{s,img} = f
  img

def session(f: Frame) -> S.Session:
  Frame{s,img} = f
  s
