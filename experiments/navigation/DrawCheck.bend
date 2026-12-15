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
import ../../../UniiBots/native/window/Draw.bend as B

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
        +reference : P.Frame <- IO.pure(P.Frame,P.redraw(True{},x,cfg,w,h))
        a : Nat <- IO.now()
        # Independent oracle for the new painter, including primitive filtering.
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
    +s : S.Session <- S.start(cfg,width,u,vh)
    +opening : P.Frame = P.draw(s,cfg,w,h)
    Q.assert(U32.is_zero(V.diff(opening,P.redraw(True{},s,cfg,w,h),w,h)),"first redraw differs")
    a : Nat <- IO.now()
    first : G.ResultFrame <- G.draw(True{},s,cfg,w,h)
    b : Nat <- IO.now()
    checked : S.Session <- check_frame(first,opening,a,b,w,h)
    x : S.Session <- S.batch(T.begin(),P.session(opening),cfg,vh,U32.to_f32(u))
    +ready : S.Session = P.session(P.redraw(True{},x,cfg,w,h))
    IO.print("PASS opening width=" ++ U32.show(w) ++ " reuse=" ++ U32.show(Bool.to_u32(reuse)))
    compare(T.repeat(2n),1,cfg,ready,ready,w,h,u)

# A 4 px block straddles both axes at 64. Include partial alpha, an empty
# clip in some children, a shadow and blocks outside the top and left edges.
def tile(x: U32, y: U32, red: F32, rest: B.Prims) -> B.Prims:
  B.PBlk{x,y,4294967295,4294967295,4294967295,4294967295,red,0.2,0.4,0.7,rest}

def edges(+w: U32, +h: U32) -> IO(Unit):
  bg : B.Prims = B.PBox{0.0,0.0,320.0,320.0,0.0,0.6,0.5,0.9,1.0,B.PNil{}}
  shadow : B.Prims = B.PShd{61.5,50.0,24.0,24.0,3.0,4.0,0.0,0.0,0.0,0.45,bg}
  begin : B.Prims = B.PBeg{50.0,60.0,16.0,10.0,3.0,shadow}
  ink = tile(1086,1086,1.0,tile(1087,1087,0.0,tile(1088,1088,0.5,begin)))
  clip : B.Prims = B.PEnd{50.0,60.0,16.0,10.0,3.0,ink}
  +ps = tile(1022,1023,0.5,tile(1084,1084,0.4,tile(1151,1151,0.3,clip)))
  +k = R.depth(w,h)
  a = R.render(k,ps,w,h)
  b = P.single(k,ps,w,h)
  Q.assert(U32.is_zero(Q.diff(6n+k,a,b,0,0,w,h)),"cell boundaries or clipping")

def main() -> IO(Unit):
  do IO<Unit>:
    Q.assert(Bool.not(P.enabled(P.desktop(P.AfterOpen{},1),False{}))
      && Bool.not(P.enabled(P.desktop(P.AfterOpen{},2),True{}))
      && P.enabled(P.desktop(P.AfterOpen{},2),False{})
      && Bool.not(P.enabled(P.desktop(P.Original{},2),False{})),"desktop scale or fallback")
    Q.assert(Bool.not(P.enabled(P.Original{},False{})) && Bool.not(P.enabled(P.Original{},True{}))
      && Bool.not(P.enabled(P.AfterOpen{},True{})) && P.enabled(P.AfterOpen{},False{})
      && P.enabled(P.Always{},True{}) && P.enabled(P.Always{},False{}),"opening policy")
    edges(64,64)
    edges(65,67)
    edges(128,128)
    edges(257,139)
    IO.print("PASS cell boundaries=4")
    Q.assert(G.detailed(20) && Bool.not(G.detailed(9)) && Bool.not(G.detailed(44)),"control order")
    Q.assert(G.valid(G.parts(G.Cuts{2n,5n,6n,9n},1n,12n),11)
      && Bool.not(G.valid(G.Split{1,3,1,3,3},10)),"invalid accounting accepted")
    +fs : F.Fonts <- F.prepared("build/reader/")
    test(fs,True{},800,560,2)
    test(fs,False{},800,560,2)
    test(fs,True{},371,413,2)
    test(fs,True{},800,560,1)
    test(fs,False{},1440,960,2)
