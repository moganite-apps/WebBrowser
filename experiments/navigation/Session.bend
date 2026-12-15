import Base
import ./Pages.bend as D
import ./Layout.bend as L
import ./History.bend as H
import ./Controls.bend as C
import ../reader/Flow.bend as F
import ../reader/Paint.bend as P

type Config is Data:
  Config{dir: String, fonts: F.Fonts, reuse: Bool}

# The spare owns only line positions, text and link boxes. Never park an image or glyph runs.
type Spare is Data:
  Empty{}
  Saved{route: D.Route, layout: L.Layout}

type Session is Data:
  Session{width: U32, scale: U32, layout: L.Layout, spare: Spare, model: C.Model, ink: List<&2,P.Run>}

def model(s: Session) -> C.Model:
  Session{w,u,l,sp,m,runs} = s
  m

def layout(s: Session) -> L.Layout:
  Session{w,u,l,sp,m,runs} = s
  l

def route(s: Session) -> D.Route:
  H.route(C.history(model(s)))

def ready(+l: L.Layout, w: U32, u: U32, h: U32, sp: Spare, m: C.Model) -> Session:
  Session{w,u,l,sp,C.clamp(m,l,h),[]}

def open(cfg: Config, +w: U32, u: U32, h: U32, +m: C.Model, sp: Spare) -> IO(Session):
  Config{dir,fs,reuse} = cfg
  do IO<Session>:
    l : L.Layout <- L.load(dir,H.route(C.history(m)),fs,w)
    return ready(l,w,u,h,sp,m)

def start(cfg: Config, w: U32, u: U32, h: U32) -> IO(Session):
  open(cfg,w,u,h,C.init(H.start()),Empty{})

def resize(fits: Bool, cfg: Config, w: U32, u: U32, h: U32, m: C.Model,
  +l: L.Layout, sp: Spare, ink: List<&2,P.Run>) -> IO(Session):
  match fits:
    case True{}:
      IO.pure(Session,Session{w,u,l,sp,C.clamp(m,l,h),ink})
    case False{}:
      open(cfg,w,u,h,C.init(C.history(m)),Empty{})

def resized(s: Session, cfg: Config, +w: U32, +u: U32, h: U32) -> IO(Session):
  Session{old,scale,l,sp,m,ink} = s
  fits = U32.is_eq(old,w) && U32.is_eq(scale,u)
  resize(fits,cfg,w,u,h,m,l,sp,ink)

def cached(sp: Spare, route: D.Route) -> Maybe<&2,L.Layout>:
  match sp:
    case Saved{r,l}:
      Bool.pick(Maybe<&2,L.Layout>,D.same(r,route),Some{l},None{})
    case Empty{}:
      None{}

def land(hit: Maybe<&2,L.Layout>, cfg: Config, w: U32, u: U32, h: U32, m: C.Model, sp: Spare) -> IO(Session):
  match hit:
    case Some{l}:
      IO.pure(Session,ready(l,w,u,h,sp,m))
    case None{}:
      open(cfg,w,u,h,m,sp)

def keep(cfg: Config, old: D.Route, l: L.Layout) -> Spare:
  Config{dir,fs,reuse} = cfg
  Bool.pick(Spare,reuse,Saved{old,l},Empty{})

def move(same: Bool, +cfg: Config, s: Session, +m: C.Model, h: U32) -> IO(Session):
  match same s:
    case True{} Session{w,u,+l,sp,old,ink}:
      IO.pure(Session,Session{w,u,l,sp,C.clamp(m,l,h),ink})
    case False{} Session{w,u,l,sp,old,ink}:
      hit = cached(sp,H.route(C.history(m)))
      land(hit,cfg,w,u,h,m,keep(cfg,H.route(C.history(old)),l))

def input(e: Event, +s: Session, cfg: Config, +h: U32, scale: F32) -> IO(Session):
  +m = C.event(e,model(s),layout(s),h,scale)
  move(D.same(route(s),H.route(C.history(m))),cfg,s,m,h)

def batch(xs: List<Event>, s: Session, +cfg: Config, +h: U32, +scale: F32) -> IO(Session):
  match xs:
    case Nil{}:
      IO.pure(Session,s)
    case e <> rest:
      do IO<Session>:
        next : Session <- input(e,s,cfg,h,scale)
        batch(rest,next,cfg,h,scale)
