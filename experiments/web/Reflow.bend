# Anchor a late layout to the first visible words. Prefer the nearest
# occurrence when repeated lines match. Keep the offset if the text vanished.
import Base
import ../reader/Flow.bend as F
import ../navigation/Layout.bend as L
import ../navigation/History.bend as H
import ../navigation/Pages.bend as D

def nearest(xs: List<&2,F.Line>, +key: String, +y: U32, +best: U32, +distance: U32) -> U32:
  match xs:
    case Nil{}: best
    case F.Line{+top,st,s} <> rest:
      +delta = (U32.max(top,y) - U32.min(top,y) : U32)
      +ok = (delta < distance : U32) && String.contains(s,key)
      nearest(rest,key,y,Bool.pick(U32,ok,top,best),Bool.pick(U32,ok,delta,distance))

def anchor(xs: List<&2,F.Line>, next: List<&2,F.Line>, +scroll: F32, +y: U32, s: String, found: Bool) -> F32:
  match xs found:
    case _ True{}:
      target = nearest(next,String.take(s,20n),y,y,4294967295)
      (scroll + U32.to_f32(target) - U32.to_f32(y) : F32)
    case Nil{} _: scroll
    case F.Line{+top,st,text} <> rest _:
      anchor(rest,next,scroll,top,text,(U32.to_f32(top) >= scroll : F32))

def offset(top: Bool, old: F.Page, next: F.Page, y: F32) -> F32:
  match top:
    case True{}: 0.0
    case False{}:
      F.Page{x,h,lines} = old
      F.Page{u,v,after} = next
      anchor(lines,after,y,0,"",False{})

def focus(target: Maybe<&2,D.Route>, xs: List<&2,L.Box>, +previous: U32, +fallback: U32) -> U32:
  match target xs:
    case Some{+to} L.Box{+id,dest,y,w,x,h} <> rest:
      +ok = D.same(to,dest)
      use = ok && (U32.is_zero(fallback) || U32.is_eq(id,previous))
      focus(Some{to},rest,previous,Bool.pick(U32,use,id,fallback))
    case _ _: fallback

def remember(+hist: H.History, +old: L.Layout, +next: L.Layout) -> H.History:
  +y = H.scroll(hist)
  id = L.target(L.links(old),H.focus(hist))
  H.remember(hist,offset(F32.is_eq(y,0.0),L.page(old),L.page(next),y),focus(id,L.links(next),H.focus(hist),0))
