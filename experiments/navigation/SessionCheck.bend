import Base
import ./Pages.bend as D
import ./Layout.bend as L
import ./History.bend as H
import ./Controls.bend as C
import ./Session.bend as S
import ../reader/Flow.bend as F
import ../redraw/Check.bend as T

def key(n: U32) -> Event:
  Key{n,True{}}

def click(+x: F32, +y: F32) -> List<Event>:
  [Press{0,Tool.Mouse{},x,y,1,0,True{}},Press{0,Tool.Mouse{},x,y,2,0,False{}}]

def found(v: Maybe<&2,L.Layout>) -> Bool:
  match v:
    case Some{l}:
      True{}
    case None{}:
      False{}

def saved(s: S.Session, r: D.Route) -> Bool:
  S.Session{w,u,l,sp,m,ink} = s
  found(S.cached(sp,r))

def at(+s: S.Session, r: D.Route, y: U32) -> Bool:
  D.same(S.route(s),r) && U32.is_eq(C.offset(S.model(s)),y)

def boxes(xs: List<&2,L.Box>, +l: L.Layout, +x: F32) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case L.Box{+id,to,+y,w,offset,height} <> rest:
      +top = U32.to_f32((y + L.bar() : U32))
      U32.is_eq(L.link_at(l,x,top,0),id) && U32.is_zero(L.link_at(l,(x - 0.5 : F32),top,0))
        && U32.is_zero(L.link_at(l,(x + w + 0.1 : F32),top,0))
        && U32.is_eq(L.link_at(l,x,53.0,(y - 1 : U32)),id) && U32.is_zero(L.link_at(l,x,51.0,y))
        && boxes(rest,l,x)

def wrapped(fs: F.Fonts) -> Bool:
  item : D.Item = D.Anchor{D.Dawn{},"Uma linha longa demais para caber inteira nesta janela estreita"}
  +l = L.build([item],fs,360)
  U32.is_eq(L.count(l),1) && Nat.is_lt(1n,List.length(&2,L.Box,L.links(l)))
    && boxes(L.links(l),l,U32.to_f32(L.left(L.page(l))))

def pointer(+s: S.Session, +cfg: S.Config, +scale: F32) -> IO(Unit):
  +l = S.layout(s)
  +px = ((U32.to_f32(L.left(L.page(l))) + 8.0) * scale : F32)
  +py = ((L.reveal(L.links(l),1,10000.0,508) + 66.0) * scale : F32)
  +down : Event = Press{0,Tool.Mouse{},px,py,1,0,True{}}
  +up : Event = Press{0,Tool.Mouse{},px,py,2,0,False{}}
  do IO<Unit>:
    canceled : S.Session <- S.batch([down,Lost{0},up],s,cfg,508,scale)
    T.assert(at(canceled,D.Index{},0),"pointer cancel")
    away : S.Session <- S.batch([down,Press{0,Tool.Mouse{},0.0,0.0,2,0,False{}}],s,cfg,508,scale)
    T.assert(at(away,D.Index{},0),"release outside link")
    +one : S.Session <- S.batch(click(px,py),s,cfg,508,scale)
    T.assert(at(one,D.Dawn{},0),"first link")
    +back : S.Session <- S.batch(click((28.0 * scale : F32),(26.0 * scale : F32)),one,cfg,508,scale)
    T.assert(at(back,D.Index{},0) && U32.is_eq(H.focus(C.history(S.model(back))),1),"toolbar back")
    +again : S.Session <- S.batch(click((68.0 * scale : F32),(26.0 * scale : F32)),back,cfg,508,scale)
    T.assert(at(again,D.Dawn{},0),"toolbar forward")
    +home : S.Session <- S.batch(click((108.0 * scale : F32),(26.0 * scale : F32)),again,cfg,508,scale)
    T.assert(at(home,D.Index{},0) && H.previous(C.history(S.model(home))),"index button")

def exercise(+fs: F.Fonts, +u: U32, +reuse: Bool) -> IO(Unit):
  +cfg : S.Config = S.Config{"",fs,reuse}
  +scale = U32.to_f32(u)
  do IO<Unit>:
    +start : S.Session <- S.start(cfg,800,u,508)
    T.assert(U32.is_eq(L.count(S.layout(start)),3),"index links")
    pointer(start,cfg,scale)
    +read : S.Session <- S.batch([key(9),key(9),key(13),key(63233),key(63233)],start,cfg,508,scale)
    T.assert(at(read,D.Market{},72) && U32.is_eq(Bool.to_u32(reuse),Bool.to_u32(saved(read,D.Index{}))),"second link or spare")
    +tabbed : S.Session <- S.batch([key(9)],read,cfg,508,scale)
    +pos : U32 = C.offset(S.model(tabbed))
    T.assert((pos > 72 : U32),"focus reveals link")
    +next : S.Session <- S.batch([key(13),key(63233)],tabbed,cfg,508,scale)
    T.assert(at(next,D.Cinema{},36) && Bool.not(saved(next,D.Index{})),"link to cinema and eviction")
    +back : S.Session <- S.batch([key(63234)],next,cfg,508,scale)
    T.assert(at(back,D.Market{},pos),"restore reading position")
    +small : S.Session <- S.resized(back,cfg,360,u,240)
    T.assert(Bool.not(saved(small,D.Cinema{})),"stale layout after resize")
    +forward : S.Session <- S.batch([key(63235)],small,cfg,240,scale)
    T.assert(at(forward,D.Cinema{},36) && U32.is_eq(L.left(L.page(S.layout(forward))),20),"forward after resize")
    tall : S.Session <- S.resized(back,cfg,800,u,4000)
    T.assert(at(tall,D.Market{},0),"clamp after height change")
    IO.print("PASS scale=" ++ U32.show(u) ++ " reuse=" ++ U32.show(Bool.to_u32(reuse)) ++ " restored=" ++ U32.show(pos))

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.fonts()
    T.assert(wrapped(fs),"wrapped link rectangles")
    exercise(fs,1,False{})
    exercise(fs,1,True{})
    exercise(fs,2,False{})
    exercise(fs,2,True{})
