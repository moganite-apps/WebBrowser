import Base
import ./Pages.bend as D
import ./Session.bend as S
import ./Controls.bend as C
import ./History.bend as H
import ./Trace.bend as T
import ./Paint.bend as P
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG

def diff(a: P.Frame, b: P.Frame, +w: U32, +h: U32) -> U32:
  Q.diff(6n+R.depth(w,h),P.image(a),P.image(b),0,0,w,h)

def compare(xs: List<&2,T.Step>, +a: S.Config, +b: S.Config, +x: S.Session, +y: S.Session,
  +w: U32, +h: U32, +u: U32) -> IO(Unit):
  match xs:
    case Nil{}:
      IO.print("PASS width_px=" ++ U32.show(w) ++ " height_px=" ++ U32.show(h) ++ " differing_pixels=0")
    case T.Step{+code,+expected} <> tail:
      +height = P.height(h,u)
      do IO<Unit>:
        +one : S.Session <- S.input(Key{code,True{}},x,a,height,U32.to_f32(u))
        +two : S.Session <- S.input(Key{code,True{}},y,b,height,U32.to_f32(u))
        Q.assert(D.same(S.route(one),expected) && D.same(S.route(two),expected),"unexpected route")
        Q.assert(U32.is_eq(C.offset(S.model(one)),C.offset(S.model(two))),"position changed")
        +left : P.Frame = P.draw(one,a,w,h)
        +right : P.Frame = P.draw(two,b,w,h)
        Q.assert(U32.is_zero(diff(left,right,w,h)),"changed pixels on " ++ D.file(expected))
        compare(tail,a,b,P.session(left),P.session(right),w,h,u)

def with_back(s: S.Session) -> S.Session:
  S.Session{w,u,l,sp,m,ink} = s
  h = H.visit(H.visit(H.start(),D.Dawn{}),D.Index{})
  S.Session{w,u,l,sp,C.init(h),ink}

def test(+fs: F.Fonts, +width: U32, +height: U32, +u: U32) -> IO(Unit):
  +w = (width * u : U32)
  +h = (height * u : U32)
  +a : S.Config = S.Config{"",fs,False{}}
  +b : S.Config = S.Config{"",fs,True{}}
  +vh = P.height(h,u)
  do IO<Unit>:
    +s : S.Session <- S.start(a,width,u,vh)
    +begin : P.Frame = P.draw(s,a,w,h)
    active : P.Frame = P.draw(with_back(s),a,w,h)
    icons : U32 = Q.diff(6n+R.depth(w,h),P.image(begin),P.image(active),0,0,(46 * u : U32),(44 * u : U32))
    Q.assert((icons > 0 : U32),"Back must visibly enable")
    +focused : S.Session <- S.batch(T.begin(),P.session(begin),a,vh,U32.to_f32(u))
    Q.assert((diff(begin,P.draw(focused,b,w,h),w,h) > 0 : U32),"focus must change the image")
    compare(T.repeat(2n),a,b,focused,focused,w,h,u)

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.fonts()
    +cfg : S.Config = S.Config{"",fs,True{}}
    +s : S.Session <- S.start(cfg,800,1,508)
    PNG.Png.save("build/navigation/index.png",P.image(P.draw(s,cfg,800,560)),1024,800,560)
    next : S.Session <- S.batch([Key{9,True{}},Key{9,True{}},Key{13,True{}}],s,cfg,508,1.0)
    PNG.Png.save("build/navigation/feira.png",P.image(P.draw(next,cfg,800,560)),1024,800,560)
    narrow : S.Session <- S.start(cfg,371,1,361)
    focus : S.Session <- S.batch([Key{9,True{}},Key{9,True{}},Key{9,True{}}],narrow,cfg,361,1.0)
    PNG.Png.save("build/navigation/narrow.png",P.image(P.draw(focus,cfg,371,413)),512,371,413)
    test(fs,800,560,1)
    test(fs,800,560,2)
    test(fs,371,413,2)
