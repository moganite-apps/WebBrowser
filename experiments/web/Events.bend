import Base
import ./Browser.bend as B
import ./Field.bend as E

def leave(p: B.Page, mode: B.Mode, cmd: Bool) -> IO(B.State):
  do IO<B.State>:
    B.cancel(mode)
    return B.State{B.released(p),B.Reading{},cmd}

def type_text(text: String, s: B.State) -> B.State:
  match s:
    case B.State{p,B.Editing{edit,err},cmd}:
      B.State{p,B.Editing{E.insert(edit,text),""},cmd}
    case other:
      other

def navigate(key: U32, +p: B.Page, mode: B.Mode, cmd: Bool, cfg: B.Config) -> IO(B.State):
  do IO<B.State>:
    B.cancel(mode)
    B.control(p,Key{key,True{}},cfg,cmd)

def reload(url: String, p: B.Page, cfg: B.Config) -> IO(B.State):
  match url:
    case SNil{}:
      B.select(p,B.Reading{},True{})
    case other:
      B.enter(p,other,cfg,True{})

def key(code: U32, cmd: Bool, mode: B.Mode, +p: B.Page, cfg: B.Config) -> IO(B.State):
  match code cmd mode:
    case 27 c m:
      leave(p,m,c)
    case 108 True{} m:
      B.select(p,m,True{})
    case 97 True{} B.Editing{e,err}:
      IO.pure(B.State,B.State{p,B.Editing{E.select(E.value(e)),""},True{}})
    case 91 True{} m:
      navigate(63234,p,m,True{},cfg)
    case 93 True{} m:
      navigate(63235,p,m,True{},cfg)
    case 114 True{} m:
      do IO<B.State>:
        B.cancel(m)
        reload(B.current(p),p,cfg)
    case _ True{} m:
      IO.pure(B.State,B.State{p,m,True{}})
    case 13 False{} B.Editing{edit,err}:
      B.enter(p,String.trim(E.value(edit)),cfg,False{})
    case 9 False{} B.Editing{edit,err}:
      B.control(p,Key{9,True{}},cfg,False{})
    case k False{} B.Editing{edit,err}:
      IO.pure(B.State,B.State{p,B.Editing{E.key(k,edit),err},False{}})
    case _ False{} B.Loading{url,dest,ch}:
      IO.pure(B.State,B.State{p,B.Loading{url,dest,ch},False{}})
    case k False{} B.Reading{}:
      B.control(p,Key{k,True{}},cfg,False{})

def field(cfg: B.Config, px: F32, py: F32) -> Bool:
  B.Config{path,f,w,h,u} = cfg
  +scale = U32.to_f32(u)
  +x = (px / scale : F32)
  +y = (py / scale : F32)
  ((x >= 136.0) && (x < U32.to_f32(w) - 12.0) && (y >= 8.0) && (y < 44.0) : F32)

def pointer(inside: Bool, down: Bool, mode: B.Mode, p: B.Page, cmd: Bool, e: Event, cfg: B.Config) -> IO(B.State):
  match inside down mode:
    case True{} True{} m:
      B.select(p,m,cmd)
    case True{} False{} m:
      IO.pure(B.State,B.State{B.released(p),m,cmd})
    case _ _ B.Loading{a,t,job}:
      leave(p,B.Loading{a,t,job},cmd)
    case _ _ _:
      B.control(p,e,cfg,cmd)

def hover(mode: B.Mode, e: Event, p: B.Page, cmd: Bool, cfg: B.Config) -> IO(B.State):
  match mode:
    case B.Reading{}:
      B.control(p,e,cfg,cmd)
    case m:
      IO.pure(B.State,B.State{p,m,cmd})

def event(e: Event, s: B.State, +cfg: B.Config) -> IO(B.State):
  match e s:
    case Key{65590,down} B.State{p,m,c}:
      IO.pure(B.State,B.State{p,m,down})
    case Key{65591,down} B.State{p,m,c}:
      IO.pure(B.State,B.State{p,m,down})
    case Key{k,True{}} B.State{p,m,c}:
      key(k,c,m,p,cfg)
    case Text{t} state:
      IO.pure(B.State,type_text(t,state))
    case Focus{False{}} B.State{p,m,c}:
      hover(m,Focus{False{}},p,False{},cfg)
    case Press{0,t,+x,+y,n,0,+down} B.State{p,m,c}:
      pointer(field(cfg,x,y),down,m,p,c,Press{0,t,x,y,n,0,down},cfg)
    case Press{0,t,x,y,n,3,True{}} B.State{p,m,c}:
      navigate(63234,p,m,c,cfg)
    case other B.State{p,m,c}:
      hover(m,other,p,c,cfg)

def shortcut(e: Event, s: B.State) -> U32:
  match e s:
    case Key{118,True{}} B.State{p,B.Editing{a,b},True{}}:
      1
    case Key{99,True{}} B.State{p,B.Editing{E.Edit{a,b,True{}},err},True{}}:
      2
    case _ _:
      0

def value(s: B.State) -> String:
  B.State{p,m,cmd} = s
  B.shown(p,m)
