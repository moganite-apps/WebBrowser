# Toolbar actions are 1..3. Content link n is n+3. Zero means no target.
import Base
import ./History.bend as H
import ./Pages.bend as D
import ./Layout.bend as L
import ../reader/Flow.bend as F
import ../reader/Input.bend as I

type Model is Data:
  Model{history: H.History, hot: U32, pressed: U32, quit: Bool}

def init(h: H.History) -> Model:
  Model{h,0,0,False{}}

def history(m: Model) -> H.History:
  Model{h,hot,held,q} = m
  h

def offset(m: Model) -> U32:
  F32.to_u32(F32.round(H.scroll(history(m))))

def bottom(l: L.Layout, h: U32) -> F32:
  U32.to_f32(F.bottom(L.page(l),h))

def clamp(m: Model, l: L.Layout, h: U32) -> Model:
  Model{+hist,hot,held,q} = m
  y = F32.clamp(H.scroll(hist),0.0,bottom(l,h))
  Model{H.remember(hist,y,H.focus(hist)),hot,held,q}

def enabled(id: U32, h: H.History) -> Bool:
  match id:
    case 1:
      H.previous(h)
    case 2:
      H.following(h)
    case 3:
      Bool.not(D.same(H.route(h),D.Index{}))
    case _:
      False{}

def button(+x: F32, +y: F32) -> U32:
  +inside = ((y >= 8.0) && (y < 44.0) : F32)
  Bool.pick(U32,inside && ((x >= 10.0) && (x < 46.0) : F32),1,
    Bool.pick(U32,inside && ((x >= 50.0) && (x < 86.0) : F32),2,
      Bool.pick(U32,inside && ((x >= 90.0) && (x < 126.0) : F32),3,0)))

def hit(+m: Model, l: L.Layout, px: F32, py: F32, +scale: F32) -> U32:
  +x = (px / scale : F32)
  +y = (py / scale : F32)
  +b = button(x,y)
  +id = L.link_at(l,x,y,offset(m))
  Bool.pick(U32,enabled(b,history(m)),b,Bool.pick(U32,U32.is_zero(id),0,(id + 3 : U32)))

def follow(h: H.History, id: U32, target: Maybe<&2,D.Route>) -> H.History:
  match target:
    case Some{to}:
      +old = h
      H.visit(H.remember(old,H.scroll(old),id),to)
    case None{}:
      h

def activate(id: U32, +h: H.History, l: L.Layout) -> H.History:
  match id:
    case 0:
      h
    case 1:
      H.back(h)
    case 2:
      H.forward(h)
    case 3:
      Bool.pick(H.History,enabled(3,h),H.visit(h,D.Index{}),h)
    case k:
      +n = (k - 3 : U32)
      follow(h,n,L.target(L.links(l),n))

def tab(+h: H.History, +l: L.Layout, height: U32) -> Model:
  +n = L.count(l)
  +next = Bool.pick(U32,(H.focus(h) >= n : U32),1,(H.focus(h) + 1 : U32))
  pos = L.reveal(L.links(l),next,H.scroll(h),height)
  init(Bool.pick(H.History,U32.is_zero(n),h,H.remember(h,pos,next)))

def scroll(i: I.Input, +h: H.History) -> Model:
  I.Input{y,cache,q} = i
  Model{H.remember(h,y,H.focus(h)),0,0,q}

def hover(m: Model, hot: U32) -> Model:
  Model{h,old,b,q} = m
  Model{h,hot,b,q}

def hold(m: Model, +id: U32) -> Model:
  Model{h,a,b,q} = m
  Model{h,id,id,q}

def release(m: Model, +id: U32, l: L.Layout) -> Model:
  Model{+h,a,b,q} = m
  Bool.pick(Model,U32.is_eq(id,b),init(activate(id,h,l)),Model{h,id,0,q})

def event(e: Event, m: Model, +l: L.Layout, +height: U32, +scale: F32) -> Model:
  match e m:
    case _ Model{hist,a,b,True{}}:
      Model{hist,a,b,True{}}
    case Close{} Model{hist,a,b,q}:
      Model{hist,0,0,True{}}
    case Key{63234, True{}} Model{hist,a,b,q}:
      init(H.back(hist))
    case Key{63235, True{}} Model{hist,a,b,q}:
      init(H.forward(hist))
    case Key{9, True{}} Model{hist,a,b,q}:
      tab(hist,l,height)
    case Key{13, True{}} Model{+hist,a,b,q}:
      init(follow(hist,H.focus(hist),L.target(L.links(l),H.focus(hist))))
    case Key{+code, True{}} Model{+hist,a,b,q}:
      scroll(I.key(I.Input{H.scroll(hist),True{},q},code,(U32.to_f32(height) - 48.0 : F32),bottom(l,height)),hist)
    case Scroll{x,y,dx,dy} Model{+hist,a,b,q}:
      init(H.remember(hist,(H.scroll(hist) - dy / scale : F32),H.focus(hist)))
    case Move{0,t,x,y,time} +state:
      hover(state,hit(state,l,x,y,scale))
    case Press{0,t,x,y,time,0,True{}} +state:
      hold(state,hit(state,l,x,y,scale))
    case Press{0,t,x,y,time,0,False{}} +state:
      release(state,hit(state,l,x,y,scale),l)
    case Lost{0} Model{hist,a,b,q}:
      init(hist)
    case Leave{0} Model{hist,a,b,q}:
      init(hist)
    case Focus{False{}} Model{hist,a,b,q}:
      init(hist)
    case _ other:
      other
