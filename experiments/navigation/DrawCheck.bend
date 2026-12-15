import Base
import ./DrawProfile.bend as G
import ./Pages.bend as D
import ./Layout.bend as L
import ./Session.bend as S
import ./Controls.bend as C
import ./Trace.bend as T
import ./Paint.bend as P
import ./PaintCheck.bend as V
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M

def line_count(s: S.Session) -> Nat:
  S.Session{w,u,l,sp,m,ink} = s
  List.length(&2,R.Run,ink)

def missing(m: Maybe<&2,L.Layout>) -> Bool:
  match m:
    case None{}:
      True{}
    case _:
      False{}

def index_miss(s: S.Session) -> Bool:
  S.Session{w,u,l,sp,m,ink} = s
  missing(S.cached(sp,D.Index{}))

def check_frame(out: G.ResultFrame, +reference: P.Frame, +a: Nat, +b: Nat, w: U32, h: U32) -> IO(S.Session):
  G.ResultFrame{+actual,marks} = out
  +s = P.session(actual)
  +r = P.session(reference)
  do IO<S.Session>:
    Q.assert(G.valid(G.parts(marks,a,b),M.elapsed(b,a)),"split drawing time")
    Q.assert(D.same(S.route(s),S.route(r)) && U32.is_eq(C.offset(S.model(s)),C.offset(S.model(r)))
      && Nat.is_eq(line_count(s),line_count(r)),"changed session")
    Q.assert(U32.is_zero(V.diff(actual,reference,w,h)),"changed pixels")
    return s

def compare(xs: List<&2,T.Step>, +i: U32, +cfg: S.Config, +plain: S.Session, +timed: S.Session,
  +w: U32, +h: U32, +u: U32) -> IO(Unit):
  match xs:
    case Nil{}:
      IO.print("PASS frames=" ++ U32.show((i - 1 : U32)) ++ " differing_pixels=0")
    case T.Step{+code,+to} <> tail:
      +height = P.height(h,u)
      do IO<Unit>:
        +x : S.Session <- S.input(Key{code,True{}},plain,cfg,height,U32.to_f32(u))
        +y : S.Session <- S.input(Key{code,True{}},timed,cfg,height,U32.to_f32(u))
        Q.assert(D.same(S.route(y),to),"unexpected destination")
        Q.assert(Bool.not(U32.is_eq(i,20)) || (U32.is_eq(code,63234) && D.same(S.route(timed),D.Market{})
          && D.same(to,D.Index{}) && index_miss(timed) && Nat.is_eq(line_count(y),0n)),"original Back no longer a miss")
        +reference : P.Frame <- IO.pure(P.Frame,P.draw(x,cfg,w,h))
        a : Nat <- IO.now()
        out : G.ResultFrame <- G.draw(True{},y,cfg,w,h)
        b : Nat <- IO.now()
        next : S.Session <- check_frame(out,reference,a,b,w,h)
        compare(tail,(i + 1 : U32),cfg,P.session(reference),next,w,h,u)

def test(fs: F.Fonts, +reuse: Bool, +width: U32, +height: U32, +u: U32) -> IO(Unit):
  +cfg : S.Config = S.Config{"",fs,reuse}
  +w = (width * u : U32)
  +h = (height * u : U32)
  +vh = P.height(h,u)
  do IO<Unit>:
    s : S.Session <- S.start(cfg,width,u,vh)
    x : S.Session <- S.batch(T.begin(),P.session(P.draw(s,cfg,w,h)),cfg,vh,U32.to_f32(u))
    +ready : S.Session = P.session(P.draw(x,cfg,w,h))
    IO.print("width=" ++ U32.show(w) ++ " reuse=" ++ U32.show(Bool.to_u32(reuse)))
    compare(T.repeat(2n),1,cfg,ready,ready,w,h,u)

def main() -> IO(Unit):
  do IO<Unit>:
    Q.assert(G.detailed(20) && Bool.not(G.detailed(9)) && Bool.not(G.detailed(44)),"control order")
    Q.assert(G.valid(G.parts(G.Cuts{2n,5n,6n,9n},1n,12n),11)
      && Bool.not(G.valid(G.Split{1,3,1,3,3},10)),"invalid accounting accepted")
    +fs : F.Fonts <- F.prepared("build/reader/")
    test(fs,True{},800,560,2)
    test(fs,False{},800,560,2)
    test(fs,True{},371,413,2)
    test(fs,True{},800,560,1)
