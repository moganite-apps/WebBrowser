# Reuse one immutable display list for every measurement. Force the output
# through the rasterizer and check every visible pixel after the timing cut.
import Base
import ./ReplayDraw.bend as A
import ./DrawProfile.bend as G
import ./Session.bend as S
import ./Layout.bend as L
import ./Toolbar.bend as T
import ./Controls.bend as C
import ./Bins.bend as B
import ../reader/Paint.bend as R
import ../reader/Flow.bend as F
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Draw.bend as D

def scene(s: S.Session, fs: F.Fonts, page: F.Page) -> D.Prims:
  S.Session{w,u,+layout,sp,+m,old} = s
  F.Page{x,len,lines} = page
  +top = C.offset(m)
  rows = R.prepare(lines,top,(top + 509 : U32),2,old)
  T.draw(m,fs,1600,2.0,G.page(rows,layout,m,x,len,top,508,2,1600,1120))

def build(single: Bool, ps: D.Prims) -> D.Cells:
  match single:
    case True{}:
      B.build(5n,ps,1600,1120)
    case False{}:
      D.Bin.build(5n,False{},False{},0,ps,0,0,1600,1120)

def measure(single: Bool, ps: D.Prims, reference: Image) -> IO(U32):
  do IO<U32>:
    a : Nat <- IO.now()
    cells : D.Cells <- IO.pure(D.Cells,build(single,ps))
    b : Nat <- IO.now()
    image : Image <- IO.pure(Image,R.pixels(D.Frame.full(cells,5n,Pix{0})))
    Q.assert(U32.is_zero(Q.diff(11n,image,reference,0,0,1600,1120)),"different pixels")
    return M.elapsed(b,a)

def report(name: String, +xs: List<&2,U32>) -> IO(Unit):
  words = List.foldr(~&2,~U32,~List<&2,String>,~(x => tail => U32.show(x) <> tail),
    List.reverse(&2,U32,xs),[])
  do IO<Unit>:
    Q.assert(Nat.is_eq(List.length(&2,U32,xs),128n),"incomplete sample")
    IO.print(M.format(name,128,M.stats(xs)))
    IO.print(String.join(words," "))

# Alternate pair order AB BA. Both samples start with the same primitive list.
def pairs(n: Nat, +first: Bool, +ps: D.Prims, +ref: Image, xs: List<&2,U32>, ys: List<&2,U32>) -> IO(Unit):
  match n:
    case 0n:
      do IO<Unit>:
        report("original",xs)
        report("single",ys)
    case 1n+m:
      do IO<Unit>:
        +a : U32 <- measure(first,ps,ref)
        +b : U32 <- measure(Bool.not(first),ps,ref)
        pairs(m,Bool.not(first),ps,ref,Bool.pick(U32,first,b,a) <> xs,Bool.pick(U32,first,a,b) <> ys)

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.prepared("build/reader/")
    +s : S.Session <- A.back(S.Config{"",fs,True{}})
    +ps : D.Prims <- IO.pure(D.Prims,scene(s,fs,L.page(S.layout(s))))
    ref : Image <- IO.pure(Image,R.render(5n,ps,1600,1120))
    pairs(128n,False{},ps,ref,[],[])
