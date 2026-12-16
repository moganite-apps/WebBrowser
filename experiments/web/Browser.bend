# A provisional history is committed only after a successful response.
import Base
import ./Gallery.bend as G
import bend-kit-url@0.4.1.0/url.bend as U
import ./Address.bend as A
import ./Content.bend as B
import ./WebLayout.bend as W
import ./Reflow.bend as R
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

type Update is Data:
  Stable{}
  Pending{job: Chan(B.Reply), quiet: Nat}
  Applied{}

type Page is Data:
  Page{model: C.Model, items: W.Paper, layout: L.Layout, recent: List<&2,Saved>, update: Update}

type Mode is Data:
  Reading{}
  Editing{edit: E.Edit, error: String}
  Loading{address: String, destination: H.History, job: Chan(B.Initial)}

type State is Data:
  State{page: Page, mode: Mode, command: Bool}

def prepared(m: C.Model, items: B.Document, recent: List<&2,Saved>, h: U32, pair: L.Layout & W.Canvas) -> Page:
  (+layout,+canvas) = pair
  Page{C.clamp(m,layout,h),W.Paper{items,canvas,W.wake(canvas,G.State{[],G.Rest{},0},True{})},layout,recent,Stable{}}

def page(+m: C.Model, +items: B.Document, recent: List<&2,Saved>, cfg: Config) -> Page:
  Config{path,fonts,w,+h,u} = cfg
  prepared(m,items,recent,h,W.build(items,fonts,w,h))

def initial(cfg: Config) -> State:
  State{page(C.init(H.start()),B.Reader{B.home()},[],cfg),Editing{E.select(""),""},False{}}

def attach(p: Page, u: Update) -> Page:
  Page{m,i,l,r,prev} = p
  Page{m,i,l,r,u}

def carry(p: Page, g: G.State) -> Page:
  Page{m,W.Paper{items,+c,old},l,r,u} = p
  Page{m,W.Paper{items,c,W.wake(c,g,True{})},l,r,u}

# A width switch may remove links or move the first visible paragraph.
# Clear stale pointer targets and keep focus by destination.
def resized_page(old: L.Layout, p: Page, cfg: Config) -> Page:
  match p:
    case Page{m,W.Paper{B.Adaptive{v,vs},c,g},+layout,r,u}:
      Config{program,fs,w,h,scale} = cfg
      hist = R.remember(C.history(m),old,layout)
      Page{C.clamp(C.init(hist),layout,h),W.Paper{B.Adaptive{v,vs},c,g},layout,r,u}
    case other: other

def resized(s: State, +cfg: Config) -> State:
  State{Page{m,W.Paper{items,canvas,g},l,recent,update},mode,cmd} = s
  next = resized_page(l,page(m,items,recent,cfg),cfg)
  State{attach(carry(next,g),update),mode,cmd}

def history(p: Page) -> H.History:
  Page{m,i,l,r,update} = p
  C.history(m)

def released(p: Page) -> Page:
  Page{m,i,l,r,update} = p
  Page{C.init(C.history(m)),i,l,r,update}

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
      Page{m,old,l,recent,update} = p
      H.History{past,H.Entry{r,y,f},future} = next
      cache : List<&2,Saved> = Saved{url,items} <> List.take(&2,Saved,forget(recent,url),3n)
      hist : H.History = H.History{past,H.Entry{D.Web{url},y,f},future}
      State{page(C.init(hist),items,cache,cfg),Reading{},cmd}

def path(cfg: Config) -> String:
  Config{program,fs,w,h,u} = cfg
  program

# The job belongs to the displayed page. A replacement navigation closes
# its channel, even when reloading the very same address.
def stop_styles(p: Page) -> IO(Unit):
  match p:
    case Page{m,i,l,r,Pending{job,n}}: Chan.close(B.Reply,job)
    case _: IO.pure(Unit,Unit{})

def gallery(p: Page) -> G.State:
  Page{m,paper,l,r,u} = p
  W.gallery(paper)

def stop(+p: Page) -> IO(Unit):
  do IO<Unit>:
    stop_styles(p)
    G.flush(gallery(p))

def idle(p: Page) -> Page:
  Page{m,i,l,r,u} = p
  Page{m,i,l,r,Stable{}}

def queued(s: State) -> Bool:
  match s:
    case State{Page{m,i,l,r,Pending{job,n}},Reading{},cmd}: True{}
    case _: False{}

def pending(s: State) -> Bool:
  match s:
    case State{p,Reading{},cmd}: G.pending(gallery(p))
    case _: False{}

def refreshed(p: Page) -> Bool:
  match p:
    case Page{m,i,l,r,Applied{}}: True{}
    case _: False{}

def changed_scroll(u: Update, same: Bool) -> Update:
  match u same:
    case Pending{job,n} False{}: Pending{job,5n}
    case other _: other

# A partial response knows only the width at request time. If navigation
# cancels the job, Back must not restore it as a completed document.
def provisional(p: Page) -> Page:
  Page{+m,i,l,r,u} = p
  Page{m,i,l,forget(r,address(H.route(C.history(m)))),u}

def start(s: State, raw: String, program: String) -> IO(State):
  match s raw:
    case state SNil{}: IO.pure(State,state)
    case State{+p,Reading{},cmd} data:
      do IO<State>:
        job : Chan(B.Reply) <- IO.fork(B.Reply,B.styles(program,current(p),data))
        return State{attach(provisional(p),Pending{job,0n}),Reading{},cmd}
    case state _: IO.pure(State,state)

def reflow(old: Page, next: Page, height: U32) -> Page:
  Page{m,i,l,r,u} = old
  Page{a,paper,+layout,cache,v} = next
  hist = R.remember(C.history(m),l,layout)
  carry(Page{C.clamp(C.init(hist),layout,height),paper,layout,cache,Applied{}},W.gallery(i))

def replace(ok: Bool, +p: Page, +url: String, +items: B.Document, +cfg: Config) -> Page:
  match ok:
    case True{}:
      Page{m,i,l,recent,prev} = p
      Config{path,fs,w,h,u} = cfg
      cache : List<&2,Saved> = Saved{url,items} <> List.take(&2,Saved,forget(recent,url),3n)
      reflow(p,page(m,items,cache,cfg),h)
    case False{}: idle(p)

def apply(+p: Page, reply: B.Reply, cfg: Config) -> Page:
  match reply:
    case B.Loaded{+url,B.Adaptive{v,vs}}:
      replace(String.eq(url,current(p)),p,url,B.Adaptive{v,vs},cfg)
    case B.Loaded{+url,B.Styled{body,rows}}:
      replace(String.eq(url,current(p)),p,url,B.Styled{body,rows},cfg)
    case _: idle(p)

def finish(p: Page, job: Chan(B.Reply), cmd: Bool, cfg: Config,
  result: Poll<&1,&1,Maybe<&1,B.Reply>,Unit>) -> IO(State):
  match result:
    case Ready{Some{reply}}:
      do IO<State>:
        Chan.close(B.Reply,job)
        return State{apply(p,reply,cfg),Reading{},cmd}
    case Ready{None{}}:
      IO.pure(State,State{idle(p),Reading{},cmd})
    case Wait{unit}: IO.pure(State,State{p,Reading{},cmd})

# A scroll burst or a held pointer must finish before geometry can move.
def settle(p: Page, cmd: Bool, cfg: Config) -> IO(State):
  match p:
    case Page{m,i,l,r,Pending{job,1n+n}}:
      IO.pure(State,State{Page{m,i,l,r,Pending{job,n}},Reading{},cmd})
    case Page{C.Model{h,x,0,q},i,l,r,Pending{+job,0n}}:
      do IO<State>:
        got : Poll<&1,&1,Maybe<&1,B.Reply>,Unit> <- Chan.try_recv(B.Reply,job,0)
        finish(Page{C.Model{h,x,0,q},i,l,r,Pending{job,0n}},job,cmd,cfg,got)
    case other: IO.pure(State,State{other,Reading{},cmd})

def width(cfg: Config) -> U32:
  Config{program,fonts,w,h,u} = cfg
  w

def request(p: Page, +next: H.History, +url: String, cached: Maybe<&2,B.Document>,
  +cfg: Config, cmd: Bool) -> IO(State):
  match cached:
    case Some{items}:
      IO.pure(State,land(B.Loaded{url,items},p,next,cfg,cmd))
    case None{}:
      do IO<State>:
        task : Chan(B.Initial) <- IO.fork(B.Initial,B.get(path(cfg),url,width(cfg)))
        return State{released(p),Loading{url,next,task},cmd}

def visit(+p: Page, next: H.History, url: String, cached: Maybe<&2,B.Document>, cfg: Config, cmd: Bool) -> IO(State):
  do IO<State>:
    stop(p)
    request(carry(idle(p),G.reset(gallery(p))),next,url,cached,cfg,cmd)

def go(target: D.Route, p: Page, next: H.History, +cfg: Config, cmd: Bool) -> IO(State):
  match target:
    case D.Web{+url}:
      Page{m,i,l,+cache,u} = p
      visit(Page{m,i,l,cache,u},next,url,find(cache,url),cfg,cmd)
    case _:
      Page{m,i,l,cache,u} = p
      do IO<State>:
        stop(Page{m,i,l,[],u})
        return State{page(C.init(next),B.Reader{B.home()},cache,cfg),Reading{},cmd}

def changed(same: Bool, p: Page, +m: C.Model, cfg: Config, cmd: Bool) -> IO(State):
  match same:
    case True{}:
      Page{old,W.Paper{doc,+canvas,g},+l,r,update} = p
      Config{program,fs,w,h,u} = cfg
      +still = F32.is_eq(H.scroll(C.history(old)),H.scroll(C.history(m)))
      u2 = changed_scroll(update,still)
      i : W.Paper = W.Paper{doc,canvas,W.wake(canvas,g,Bool.not(still))}
      IO.pure(State,State{Page{C.clamp(m,l,h),i,l,r,u2},Reading{},cmd})
    case False{}:
      +next = C.history(m)
      go(H.route(next),p,next,cfg,cmd)

def control(+p: Page, e: Event, +cfg: Config, cmd: Bool) -> IO(State):
  Page{m,i,l,r,update} = p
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

def poll(p: Page, url: String, next: H.History, +job: Chan(B.Initial), cmd: Bool,
  +cfg: Config, result: Poll<&1,&1,Maybe<&1,B.Initial>,Unit>) -> IO(State):
  match result:
    case Wait{u}:
      IO.pure(State,State{p,Loading{url,next,job},cmd})
    case Ready{Some{B.Initial{reply,raw}}}:
      do IO<State>:
        Chan.close(B.Initial,job)
        start(land(reply,p,next,cfg,cmd),raw,path(cfg))
    case Ready{None{}}:
      IO.pure(State,State{p,Editing{E.select(url),"A leitura foi interrompida."},cmd})

def photos(s: State, cfg: Config) -> IO(State):
  match s:
    case State{Page{+m,W.Paper{doc,+canvas,g},l,r,update},Reading{},cmd}:
      Config{path,fs,w,h,u} = cfg
      do IO<State>:
        out : G.State <- G.tick(g,W.slots(canvas),C.offset(m),h,path,address(H.route(C.history(m))))
        return State{Page{m,W.Paper{doc,canvas,out},l,r,update},Reading{},cmd}
    case other: IO.pure(State,other)

def tick(s: State, +cfg: Config) -> IO(State):
  match s:
    case State{p,Loading{url,next,+job},cmd}:
      do IO<State>:
        got : Poll<&1,&1,Maybe<&1,B.Initial>,Unit> <- Chan.try_recv(B.Initial,job,0)
        poll(p,url,next,job,cmd,cfg,got)
    case State{p,Reading{},cmd}:
      do IO<State>:
        next : State <- settle(p,cmd,cfg)
        photos(next,cfg)
    case other:
      IO.pure(State,other)

def cancel(m: Mode) -> IO(Unit):
  match m:
    case Loading{url,next,job}:
      Chan.close(B.Initial,job)
    case _:
      IO.pure(Unit,Unit{})

def select(+p: Page, +mode: Mode, cmd: Bool) -> IO(State):
  do IO<State>:
    cancel(mode)
    return State{released(p),Editing{E.select(shown(p,mode)),""},cmd}
