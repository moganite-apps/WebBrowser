# Probe the native reader without putting clocks into the interactive renderer.
# Boundaries bracket the same calls as Paint.paint and reader/Paint.render.
import Base
import ./Paint.bend as P
import ./Session.bend as S
import ./Layout.bend as L
import ./Controls.bend as C
import ./Toolbar.bend as T
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Timing.bend as M
import ../../../UniiBots/native/window/Draw.bend as D

type Marks is Data:
  Plain{}
  Cuts{glyphs: Nat, page: Nat, toolbar: Nat, bins: Nat}

type ResultFrame is Data:
  ResultFrame{frame: P.Frame, marks: Marks}

type Parts is Data:
  Control{}
  Split{glyphs: U32, page: U32, toolbar: U32, bins: U32, pixels: U32}

def parts(m: Marks, start: Nat, end: Nat) -> Parts:
  match m:
    case Plain{}:
      Control{}
    case Cuts{+a,+b,+c,+d}:
      Split{M.elapsed(a,start),M.elapsed(b,a),M.elapsed(c,b),M.elapsed(d,c),M.elapsed(end,d)}

def valid(p: Parts, draw: U32) -> Bool:
  match p:
    case Control{}:
      True{}
    case Split{a,b,c,d,e}:
      U32.is_eq((a + b + c + d + e : U32),draw)

def page(visible: List<&2,R.Run>, layout: L.Layout, m: C.Model, +x: U32, len: U32, +top: U32,
  vh: U32, +u: U32, +w: U32, +h: U32) -> D.Prims:
  +scale = U32.to_f32(u)
  bg = P.background(w,h,scale,top,vh,len)
  under = P.decorate(L.links(layout),m,U32.to_f32(x),top,scale,bg)
  P.ink(visible,x,top,u,w,h,under)

def measured(p: F.Page, s: S.Session, cfg: S.Config, +w: U32, +h: U32) -> IO(ResultFrame):
  F.Page{x,len,lines} = p
  S.Session{width,+u,+layout,sp,+m,old} = s
  S.Config{dir,fs,reuse} = cfg
  +top = C.offset(m)
  +vh = P.height(h,u)
  +depth = R.depth(w,h)
  do IO<ResultFrame>:
    +runs : List<&2,R.Run> <- IO.pure(List<&2,R.Run>,R.prepare(lines,top,(top + vh + 1 : U32),u,old))
    glyphs : Nat <- IO.now()
    body : D.Prims <- IO.pure(D.Prims,page(runs,layout,m,x,len,top,vh,u,w,h))
    placed : Nat <- IO.now()
    ps : D.Prims <- IO.pure(D.Prims,T.draw(m,fs,w,U32.to_f32(u),body))
    toolbar : Nat <- IO.now()
    cells : D.Cells <- IO.pure(D.Cells,D.Bin.build(depth,False{},False{},0,ps,0,0,w,h))
    bins : Nat <- IO.now()
    image : Image <- IO.pure(Image,R.pixels(D.Frame.full(cells,depth,Pix{0})))
    kept : List<&2,R.Run> = Bool.pick(List<&2,R.Run>,U32.is_eq(u,2),runs,[])
    next : S.Session = S.Session{width,u,layout,sp,m,kept}
    return ResultFrame{P.Frame{next,image},Cuts{glyphs,placed,toolbar,bins}}

def draw(split: Bool, +s: S.Session, cfg: S.Config, w: U32, h: U32) -> IO(ResultFrame):
  match split:
    case False{}:
      IO.pure(ResultFrame,ResultFrame{P.draw(s,cfg,w,h),Plain{}})
    case True{}:
      measured(L.page(S.layout(s)),s,cfg,w,h)

# One-based frame index. Alternate complete 11-action cycles ABBA BAAB.
def detailed(frame: U32) -> Bool:
  +i = U32.mod(((frame - 1) / 11 : U32),8)
  U32.is_eq(i,1) || U32.is_eq(i,2) || U32.is_eq(i,4) || U32.is_eq(i,7)
