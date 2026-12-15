# A provisional history is committed only after a successful response.
import Base
import bend-kit-url@0.4.1.0/url.bend as U
import ./Address.bend as A
import ./Content.bend as B
import ./WebLayout.bend as W
import ./Field.bend as E
import ../navigation/Pages.bend as D
import ../navigation/History.bend as H
import ../navigation/Layout.bend as L
import ../navigation/Controls.bend as C
import ../reader/Flow.bend as F

type Config is Data:
  Config{program: String, fonts: F.Fonts, width: U32, height: U32, scale: U32}

type Saved is Data:
  Saved{url: String, items: B.Document}

type Page is Data:
  Page{model: C.Model, items: W.Paper, layout: L.Layout, recent: List<&2,Saved>}

type Mode is Data:
  Reading{}
  Editing{edit: E.Edit, error: String}
  Loading{address: String, destination: H.History, job: Chan(B.Reply)}

type State is Data:
  State{page: Page, mode: Mode, command: Bool}

def prepared(m: C.Model, items: B.Document, recent: List<&2,Saved>, h: U32, pair: L.Layout & W.Canvas) -> Page:
  (+layout,canvas) = pair
  Page{C.clamp(m,layout,h),W.Paper{items,canvas},layout,recent}

def page(+m: C.Model, +items: B.Document, recent: List<&2,Saved>, cfg: Config) -> Page:
  Config{path,fonts,w,+h,u} = cfg
  prepared(m,items,recent,h,W.build(items,fonts,w,h))

def initial(cfg: Config) -> State:
  State{page(C.init(H.start()),B.Reader{B.home()},[],cfg),Editing{E.select(""),""},False{}}

def resized(s: State, cfg: Config) -> State:
  State{Page{m,W.Paper{items,canvas},l,recent},mode,cmd} = s
  State{page(m,items,recent,cfg),mode,cmd}

def history(p: Page) -> H.History:
  Page{m,i,l,r} = p
  C.history(m)

def released(p: Page) -> Page:
  Page{m,i,l,r} = p
  Page{C.init(C.history(m)),i,l,r}

def address(r: D.Route) -> String:
  match r:
    case D.Web{url}:
      url
    case _:
      ""

def current(p: Page) -> String:
  address(H.route(history(p)))

def shown(p: Page, mode: Mode) -> String:
  match mode:
    case Editing{e,err}:
      E.value(e)
    case Loading{url,next,chan}:
      url
    case Reading{}:
      current(p)

def find(xs: List<&2,Saved>, +url: String) -> Maybe<&2,B.Document>:
  match xs:
    case Nil{}:
      None{}
    case Saved{key,items} <> tail:
      Bool.pick(Maybe<&2,B.Document>,String.eq(key,url),Some{items},find(tail,url))

def forget(xs: List<&2,Saved>, +url: String) -> List<&2,Saved>:
  match xs:
    case Nil{}:
      []
    case Saved{+key,items} <> tail:
      +rest = forget(tail,url)
      Bool.pick(List<&2,Saved>,String.eq(key,url),rest,Saved{key,items} <> rest)

def land(reply: B.Reply, p: Page, next: H.History, cfg: Config, cmd: Bool) -> State:
  match reply:
    case B.Problem{why}:
      State{p,Editing{E.select(address(H.route(next))),why},cmd}
    case B.Loaded{+url,+items}:
      Page{m,old,l,recent} = p
      H.History{past,H.Entry{r,y,f},future} = next
      cache : List<&2,Saved> = Saved{url,items} <> List.take(&2,Saved,forget(recent,url),3n)
      hist : H.History = H.History{past,H.Entry{D.Web{url},y,f},future}
      State{page(C.init(hist),items,cache,cfg),Reading{},cmd}

def path(cfg: Config) -> String:
  Config{program,fs,w,h,u} = cfg
  program

def visit(p: Page, +next: H.History, +url: String, cached: Maybe<&2,B.Document>,
  cfg: Config, cmd: Bool) -> IO(State):
  match cached:
    case Some{items}:
      IO.pure(State,land(B.Loaded{url,items},p,next,cfg,cmd))
    case None{}:
      do IO<State>:
        task : Chan(B.Reply) <- IO.fork(B.Reply,B.get(path(cfg),url))
        return State{released(p),Loading{url,next,task},cmd}

def go(target: D.Route, p: Page, next: H.History, +cfg: Config, cmd: Bool) -> IO(State):
  match target:
    case D.Web{+url}:
      Page{m,i,l,+cache} = p
      visit(Page{m,i,l,cache},next,url,find(cache,url),cfg,cmd)
    case _:
      Page{m,i,l,cache} = p
      IO.pure(State,State{page(C.init(next),B.Reader{B.home()},cache,cfg),Reading{},cmd})

def changed(same: Bool, p: Page, m: C.Model, cfg: Config, cmd: Bool) -> IO(State):
  match same:
    case True{}:
      Page{old,i,+l,r} = p
      Config{program,fs,w,h,u} = cfg
      IO.pure(State,State{Page{C.clamp(m,l,h),i,l,r},Reading{},cmd})
    case False{}:
      +next = C.history(m)
      go(H.route(next),p,next,cfg,cmd)

def control(+p: Page, e: Event, +cfg: Config, cmd: Bool) -> IO(State):
  Page{m,i,l,r} = p
  Config{path,fs,w,h,u} = cfg
  +next = C.event(e,m,l,h,U32.to_f32(u))
  changed(D.same(H.route(history(p)),H.route(C.history(next))),p,next,cfg,cmd)

def submit(+p: Page, raw: String, parsed: Maybe<&2,U.Abs>, cfg: Config, cmd: Bool) -> IO(State):
  match parsed:
    case None{}:
      IO.pure(State,State{released(p),Editing{E.select(raw),"Digite um endereço HTTP ou HTTPS válido."},cmd})
    case Some{dest}:
      +url = A.show(dest)
      +h = history(p)
      next = Bool.pick(H.History,String.eq(url,current(p)),h,H.visit(h,D.Web{url}))
      visit(p,next,url,None{},cfg,cmd)

def enter(p: Page, +raw: String, cfg: Config, cmd: Bool) -> IO(State):
  submit(p,raw,A.address(raw),cfg,cmd)

def poll(p: Page, url: String, next: H.History, +job: Chan(B.Reply), cmd: Bool,
  cfg: Config, result: Poll<&1,&1,Maybe<&1,B.Reply>,Unit>) -> IO(State):
  match result:
    case Wait{u}:
      IO.pure(State,State{p,Loading{url,next,job},cmd})
    case Ready{Some{reply}}:
      do IO<State>:
        Chan.close(B.Reply,job)
        return land(reply,p,next,cfg,cmd)
    case Ready{None{}}:
      IO.pure(State,State{p,Editing{E.select(url),"A leitura foi interrompida."},cmd})

def tick(s: State, cfg: Config) -> IO(State):
  match s:
    case State{p,Loading{url,next,+job},cmd}:
      do IO<State>:
        got : Poll<&1,&1,Maybe<&1,B.Reply>,Unit> <- Chan.try_recv(B.Reply,job,0)
        poll(p,url,next,job,cmd,cfg,got)
    case other:
      IO.pure(State,other)

def cancel(m: Mode) -> IO(Unit):
  match m:
    case Loading{url,next,job}:
      Chan.close(B.Reply,job)
    case _:
      IO.pure(Unit,Unit{})

def select(+p: Page, +mode: Mode, cmd: Bool) -> IO(State):
  do IO<State>:
    cancel(mode)
    return State{released(p),Editing{E.select(shown(p,mode)),""},cmd}
