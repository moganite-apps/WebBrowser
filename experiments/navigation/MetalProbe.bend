# One executable, no window. Swap the first two calls to the same Frame.node!
# entry. The last call always paints the index. Keep checks outside the clocks.
import Base
import ./BinProbe.bend as B
import ./Session.bend as S
import ./Layout.bend as L
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Draw.bend as D

def paint(cells: D.Cells) -> Image:
  R.pixels(D.Frame.full(cells,5n,Pix{0}))

def check(flat: Image, +a: Image, b: Image) -> IO(Unit):
  do IO<Unit>:
    Q.assert(U32.is_zero(Q.diff(11n,flat,Pix{123456},0,0,1600,1120)),"flat result")
    Q.assert(Bool.not(U32.is_zero(Q.diff(11n,a,Pix{123456},0,0,1600,1120))),"empty index")
    Q.assert(U32.is_zero(Q.diff(11n,a,b,0,0,1600,1120)),"different index pixels")

def run(+flat: Bool, name: String) -> IO(Unit):
  do IO<Unit>:
    +start : Nat <- IO.now()
    +fs : F.Fonts <- F.prepared("build/reader/")
    +s : S.Session <- S.start(S.Config{"",fs,False{}},800,2,508)
    +cells : D.Cells <- IO.pure(D.Cells,B.build(False{},B.scene(s,fs,L.page(S.layout(s)))))
    first : D.Cells = Bool.pick(D.Cells,flat,D.CPix{123456},cells)
    next : D.Cells = Bool.pick(D.Cells,flat,cells,D.CPix{123456})
    +a : Nat <- IO.now()
    +x : Image <- IO.pure(Image,paint(first))
    +b : Nat <- IO.now()
    +y : Image <- IO.pure(Image,paint(next))
    +c : Nat <- IO.now()
    z : Image <- IO.pure(Image,paint(cells))
    d : Nat <- IO.now()
    check(Bool.pick(Image,flat,x,y),Bool.pick(Image,flat,y,x),z)
    n : U32 <- IO.thread_count()
    IO.print(name ++ " " ++ U32.show(n) ++ " " ++ U32.show(M.elapsed(a,start)) ++ " "
      ++ U32.show(M.elapsed(b,a)) ++ " " ++ U32.show(M.elapsed(c,b)) ++ " " ++ U32.show(M.elapsed(d,c)))

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> "flat" <> Nil{}:
      run(True{},"flat")
    case _ <> "index" <> Nil{}:
      run(False{},"index")
    case _ <> "trace" <> Nil{}:
      # Allow a sampler to attach, then keep symbols available until it stops.
      do IO<Unit>:
        IO.sleep(2000)
        run(True{},"flat")
        IO.sleep(4000)
    case _:
      IO.die(Unit,2,"Usage: MetalProbe flat|index|trace")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
