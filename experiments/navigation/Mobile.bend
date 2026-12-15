# Portable CPU probe. Use a fixed portrait viewport, local assets and the
# navigation trace. No Window, GPU requirement or physical display timing.
import Base
import ./Trace.bend as T
import ./Pages.bend as D
import ./Session.bend as S
import ./Paint.bend as P
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M

def equal(a: P.Frame, b: P.Frame) -> Bool:
  U32.is_zero(Q.diff(6n+R.depth(720,1440),P.image(a),P.image(b),0,0,720,1440))

# Consume the rendered image even in timing mode. This samples one pixel
# per frame. Only check mode compares every pixel.
def pixel(+k: Nat, img: Image, +x: U32, +y: U32) -> U32:
  match k img:
    case _ Pix{rgb}:
      rgb
    case 0n Qua{_,_,_,_}:
      0
    case 1n+e Qua{a,b,c,d}:
      +side = U32.shln(1,e)
      +left = (x < side : U32)
      row = Bool.pick(Image,(y < side : U32),Bool.pick(Image,left,a,b),Bool.pick(Image,left,c,d))
      pixel(e,row,U32.mod(x,side),U32.mod(y,side))

def compare(xs: List<&2,T.Step>, s: S.Session, +cfg: S.Config, +n: U32) -> IO(Unit):
  match xs:
    case Nil{}:
      do IO<Unit>:
        Q.assert(U32.is_eq(n,22),"frame count")
        IO.print("PASS navigation=22 differing_pixels=0")
    case T.Step{key,route} <> rest:
      do IO<Unit>:
        +next : S.Session <- S.input(Key{key,True{}},s,cfg,668,2.0)
        Q.assert(D.same(S.route(next),route),"destination")
        +plain : P.Frame = P.draw(next,cfg,720,1440)
        candidate : P.Frame = P.redraw(True{},next,cfg,720,1440)
        Q.assert(equal(plain,candidate),"pixel mismatch")
        compare(rest,P.session(plain),cfg,(n + 1 : U32))

def play(xs: List<&2,T.Step>, s: S.Session, +cfg: S.Config, +use_bins: Bool,
  +rows: List<&2,M.Sample>, +tick: Nat, sum: U32) -> IO(Unit):
  match xs:
    case Nil{}:
      do IO<Unit>:
        Q.assert(Nat.is_eq(List.length(&2,M.Sample,rows),44n),"frame count")
        IO.print("frames=44 sample=" ++ U32.show(sum))
        IO.print(M.report(~M.drawing,"draw_ms",rows))
        IO.print(M.report(~M.total,"input_to_image_ms",rows))
    case T.Step{key,route} <> rest:
      do IO<Unit>:
        +next : S.Session <- S.input(Key{key,True{}},s,cfg,668,2.0)
        Q.assert(D.same(S.route(next),route),"destination")
        ready : Nat <- IO.now()
        +frame : P.Frame <- IO.pure(P.Frame,P.redraw(use_bins,next,cfg,720,1440))
        stamp : U32 <- IO.pure(U32,pixel(11n,P.image(frame),112,248))
        +done : Nat <- IO.now()
        play(rest,P.session(frame),cfg,use_bins,M.split(tick,ready,done,done,done) <> rows,done,(sum + stamp : U32))

def dispatch(check: Bool, s: S.Session, cfg: S.Config, bins: Bool, tick: Nat, sum: U32) -> IO(Unit):
  match check:
    case True{}:
      compare(T.repeat(2n),s,cfg,0)
    case False{}:
      play(T.repeat(4n),s,cfg,bins,[],tick,sum)

def run(check: Bool, +bins: Bool, label: String) -> IO(Unit):
  do IO<Unit>:
    threads : U32 <- IO.thread_count()
    IO.print(label ++ " 720x1440 workers=" ++ U32.show(threads))
    a : Nat <- IO.now()
    fs : F.Fonts <- F.prepared("build/reader/")
    +cfg : S.Config = S.Config{"",fs,False{}}
    first : S.Session <- S.start(cfg,360,2,668)
    +f : P.Frame <- IO.pure(P.Frame,P.draw(first,cfg,720,1440))
    one : U32 <- IO.pure(U32,pixel(11n,P.image(f),112,248))
    +b : Nat <- IO.now()
    next : S.Session <- S.batch(T.begin(),P.session(f),cfg,668,2.0)
    +focused : P.Frame <- IO.pure(P.Frame,P.redraw(bins,next,cfg,720,1440))
    two : U32 <- IO.pure(U32,pixel(11n,P.image(focused),112,248))
    c : Nat <- IO.now()
    IO.print("first_image_ms=" ++ U32.show(M.elapsed(b,a)) ++ " focus_ms=" ++ U32.show(M.elapsed(c,b)))
    ready : Nat <- IO.now()
    dispatch(check,P.session(focused),cfg,bins,ready,(one + two : U32))

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> "check" <> Nil{}:
      run(True{},False{},"check")
    case _ <> "original" <> Nil{}:
      run(False{},False{},"original")
    case _ <> "bins" <> Nil{}:
      run(False{},True{},"bins")
    case _:
      IO.die(Unit,2,"Usage: mobile check|original|bins")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
