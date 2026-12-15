import Base
import ./Pages.bend as D
import ./Controls.bend as C
import ./History.bend as H
import ./Session.bend as S
import ./Paint.bend as P
import ../reader/Flow.bend as F

def resources(+path: String) -> String:
  +suffix : String = "/Contents/MacOS/Caderno"
  Bool.pick(String,String.ends_with(path,suffix),
    String.take(path,Nat.sub(String.length(path),String.length(suffix))) ++ "/Contents/Resources/","")

def config(+dir: String, reuse: Bool) -> IO(S.Config):
  +local = String.is_empty(dir)
  do IO<S.Config>:
    fonts : F.Fonts <- F.available(Bool.pick(String,local,"build/reader/",dir),
      Bool.pick(String,local,"../UniiBots/native/window/fonts/",dir))
    return S.Config{dir,fonts,reuse}

def flags(+h: H.History) -> U32:
  (Bool.to_u32(H.previous(h)) + 2 * Bool.to_u32(H.following(h)) : U32)

def same(a: C.Model, b: C.Model) -> Bool:
  C.Model{+h,x,p,q} = a
  C.Model{+k,y,r,t} = b
  D.same(H.route(h),H.route(k)) && U32.is_eq(flags(h),flags(k)) && U32.is_eq(H.focus(h),H.focus(k))
    && U32.is_eq(x,y) && U32.is_eq(p,r) && F32.is_eq(F32.round(H.scroll(h)),F32.round(H.scroll(k)))

def quit(m: C.Model) -> Bool:
  C.Model{h,a,b,q} = m
  q

def update(idle: Bool, fast: Bool, old: Image, s: S.Session, cfg: S.Config, w: U32, h: U32) -> IO(P.Frame):
  match idle:
    case True{}:
      do IO<P.Frame>:
        IO.sleep(16)
        return P.Frame{s,old}
    case False{}:
      IO.pure(P.Frame,P.redraw(fast,s,cfg,w,h))

def receive(pair: Window & Image & List<Event>, s: S.Session,
  k: Window -> P.Frame -> List<Event> -> IO(Unit)) -> IO(Unit):
  (win,img,xs) = pair
  k(win,P.Frame{s,img},xs)

def show(f: P.Frame, win: Window, k: Window -> P.Frame -> List<Event> -> IO(Unit)) -> IO(Unit):
  P.Frame{session,img} = f
  do IO<Unit>:
    pair : Window & Image & List<Event> <- Window.frame(win,img)
    receive(pair,session,k)

def present(policy: P.Policy, pair: Window & U32 & U32, old: P.Frame, prev_w: U32, +prev_h: U32, xs: List<Event>,
  +cfg: S.Config, +u: U32, k: Window -> P.Frame -> U32 -> U32 -> List<Event> -> IO(Unit)) -> IO(Unit):
  (win,+w,raw_h) = pair
  P.Frame{+s,image} = old
  +h = U32.max(1,raw_h)
  +vh = P.height(h,u)
  fits = U32.is_eq(w,prev_w) && U32.is_eq(h,prev_h)
  do IO<Unit>:
    sized : S.Session <- S.resized(s,cfg,(w / u : U32),u,vh)
    +next : S.Session <- S.batch(xs,sized,cfg,vh,U32.to_f32(u))
    idle : Bool = fits && same(S.model(s),S.model(next))
    f : P.Frame <- update(idle,P.enabled(policy,U32.is_zero(prev_h)),image,next,cfg,w,h)
    show(f,win,handle => out => events => k(handle,out,w,h,events))

def loop(n: Nat, +policy: P.Policy, done: Bool, win: Window, f: P.Frame, w: U32, h: U32, xs: List<Event>,
  +cfg: S.Config, +u: U32) -> IO(Unit):
  match n done:
    case 1n+m False{}:
      do IO<Unit>:
        pair : Window & U32 & U32 <- Window.size(win)
        present(policy,pair,f,w,h,xs,cfg,u,handle => +out => width => height => events =>
          loop(m,policy,quit(S.model(P.session(out))),handle,out,width,height,events,cfg,u))
    case _ _:
      Window.close(win)

def start(policy: P.Policy, pair: Window & U32, +cfg: S.Config, n: Nat) -> IO(Unit):
  (win,+u) = pair
  do IO<Unit>:
    s : S.Session <- S.start(cfg,800,u,508)
    loop(n,P.desktop(policy,u),False{},win,P.Frame{s,Pix{0}},0,0,[],cfg,u)

def window() -> IO(Window):
  do IO<Window>:
    win : Window <- IO.try(Window,Window.open("Caderno de rua",800,560))
    Window.limits(win,360,292,1440,960)

def run(path: String, policy: P.Policy, native: Bool, reuse: Bool, n: Nat) -> IO(Unit):
  do IO<Unit>:
    cfg : S.Config <- config(resources(path),reuse)
    win : Window <- window()
    pair : Window & U32 <- Window.scale(win,native)
    start(policy,pair,cfg,n)
