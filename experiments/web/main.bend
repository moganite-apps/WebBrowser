import Base
import ./Scroll.bend as ScrollPaint
import ./Browser.bend as B
import ./Events.bend as E
import ./View.bend as V
import ../navigation/Paint.bend as P
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R

def paste(pair: Window & Result<&1,&1,U32 & String,String>, s: B.State) -> IO(Window & B.State):
  match pair:
    case Tuple{win,Done{text}}:
      IO.pure(Window & B.State,(win,E.type_text(String.trim(text),s)))
    case Tuple{win,Fail{e}}:
      IO.pure(Window & B.State,(win,s))

def copied(pair: Window & Result<&1,&1,U32 & String,Unit>, s: B.State) -> IO(Window & B.State):
  (win,status) = pair
  IO.pure(Window & B.State,(win,s))

def event(code: U32, win: Window, +s: B.State, e: Event, cfg: B.Config) -> IO(Window & B.State):
  match code:
    case 1:
      do IO<Window & B.State>:
        pair : Window & Result<&1,&1,U32 & String,String> <- Window.paste(win,8192)
        paste(pair,s)
    case 2:
      do IO<Window & B.State>:
        pair : Window & Result<&1,&1,U32 & String,Unit> <- Window.copy(win,E.value(s))
        copied(pair,s)
    case _:
      do IO<Window & B.State>:
        out : B.State <- E.event(e,s,cfg)
        return (win,out)

# Poll only requests already pending at frame start. Even an instant reload
# must invalidate the previous document's glyph runs before painting the reply.
def pending(s: B.State) -> Bool:
  match s:
    case B.State{p,B.Loading{u,h,ch},cmd}: True{}
    case +other: B.queued(other) || B.pending(other)

def batch(xs: List<Event>, pair: Window & B.State, +cfg: B.Config, poll: Bool, scroll: Bool) -> IO(Window & B.State & Bool & Bool):
  match xs pair:
    case Nil{} Tuple{w,+s}:
      do IO<Window & B.State & Bool & Bool>:
        out : B.State <- Bool.pick(IO(B.State),poll,B.tick(s,cfg),IO.pure(B.State,s))
        return (w,out,False{},scroll)
    case Close{} <> rest Tuple{w,s}:
      IO.pure(Window & B.State & Bool & Bool,(w,s,True{},False{}))
    case +e <> tail Tuple{w,+s}:
      do IO<Window & B.State & Bool & Bool>:
        next : Window & B.State <- event(E.shortcut(e,s),w,s,e,cfg)
        batch(tail,next,cfg,poll,ScrollPaint.wheel(scroll,e))

def update(scroll: Bool, previous: B.State, idle: Bool, field: Bool, keep: Bool, old: Image, runs: List<&2,R.Run>, s: B.State, fs: F.Fonts, u: U32,
  w: U32, h: U32, after: Bool) -> IO(V.Frame):
  match idle field:
    case True{} _:
      do IO<V.Frame>:
        IO.sleep(16)
        return V.Frame{old,runs}
    case False{} True{}:
      IO.pure(V.Frame,V.edit(previous,old,s,fs,u,w,h,runs))
    case False{} False{}:
      IO.pure(V.Frame,ScrollPaint.draw(scroll,keep,previous,old,s,fs,u,w,h,after,runs))

def resize(fits: Bool, s: B.State, cfg: B.Config) -> B.State:
  match fits:
    case True{}: s
    case False{}: B.resized(s,cfg)

def shown(pair: Window & Image & List<Event>, s: B.State, runs: List<&2,R.Run>,
  k: Window -> Image -> List<Event> -> B.State -> List<&2,R.Run> -> IO(Unit)) -> IO(Unit):
  (win,img,xs) = pair
  k(win,img,xs,s,runs)

def present(f: V.Frame, win: Window, s: B.State,
  k: Window -> Image -> List<Event> -> B.State -> List<&2,R.Run> -> IO(Unit)) -> IO(Unit):
  V.Frame{img,runs} = f
  do IO<Unit>:
    result : Window & Image & List<Event> <- Window.frame(win,img)
    shown(result,s,runs,k)

def next_frame(pair: Window & B.State & Bool & Bool, +old: B.State, previous: Image, runs: List<&2,R.Run>,
  +fits: Bool, fs: F.Fonts, u: U32, w: U32, h: U32, after: Bool,
  k: Window -> Image -> List<Event> -> B.State -> List<&2,R.Run> -> IO(Unit)) -> IO(Unit):
  match pair:
    case Tuple{win,Tuple{B.State{p,mode,cmd},Tuple{True{},any}}}:
      do IO<Unit>:
        B.stop(p)
        B.cancel(mode)
        Window.close(win)
    case Tuple{win,Tuple{+s,Tuple{False{},scroll}}}:
      +idle = fits && V.same(old,s)
      field = fits && Bool.not(idle) && V.same_body(old,s)
      keep = Bool.pick(List<&2,R.Run>,fits && V.reuse(old,s),runs,[])
      do IO<Unit>:
        f : V.Frame <- update(scroll,old,idle,field,fits && V.same_bar(old,s),previous,keep,s,fs,u,w,h,after)
        present(f,win,s,k)

def step(win: Window, +w: U32, +h: U32, +program: String, +fs: F.Fonts, +u: U32, prev_w: U32, +prev_h: U32,
  +s: B.State, old: Image, runs: List<&2,R.Run>, xs: List<Event>,
  k: Window -> Image -> List<Event> -> B.State -> List<&2,R.Run> -> U32 -> U32 -> IO(Unit)) -> IO(Unit):
  +fits = U32.is_eq(prev_w,w) && U32.is_eq(prev_h,h)
  +cfg : B.Config = B.Config{program,fs,(w / u : U32),P.height(h,u),u}
  +start = U32.is_zero(prev_h)
  poll = pending(s)
  # A pending stylesheet may change layout. Image polls are safe to
  # consider for reuse because Scroll.draw checks the gallery revision.
  scroll = fits && Bool.not(B.queued(s))
  ready = resize(fits || (start && U32.is_eq((w / u : U32),800) && U32.is_eq((h / u : U32),560)),s,cfg)
  do IO<Unit>:
    out : Window & B.State & Bool & Bool <- batch(xs,(win,ready),cfg,poll,scroll)
    next_frame(out,s,old,runs,fits,fs,u,w,h,Bool.not(start),
      handle => image => events => next => kept => k(handle,image,events,next,kept,w,h))

def sized(size: Window & U32 & U32, program: String, fs: F.Fonts, u: U32, prev_w: U32, prev_h: U32,
  s: B.State, old: Image, runs: List<&2,R.Run>, xs: List<Event>,
  k: Window -> Image -> List<Event> -> B.State -> List<&2,R.Run> -> U32 -> U32 -> IO(Unit)) -> IO(Unit):
  (win,w,h) = size
  step(win,w,h,program,fs,u,prev_w,prev_h,s,old,runs,xs,k)

def loop(n: Nat, win: Window, +program: String, +fs: F.Fonts, +u: U32, prev_w: U32, prev_h: U32,
  s: B.State, old: Image, runs: List<&2,R.Run>, xs: List<Event>) -> IO(Unit):
  match n:
    case 0n:
      Window.close(win)
    case 1n+m:
      do IO<Unit>:
        size : Window & U32 & U32 <- Window.size(win)
        sized(size,program,fs,u,prev_w,prev_h,s,old,runs,xs,
          handle => image => events => next => kept => w => h =>
            loop(m,handle,program,fs,u,w,h,next,image,kept,events))

def start(pair: Window & U32, +program: String, +fs: F.Fonts, n: Nat) -> IO(Unit):
  (win,u) = pair
  +scale = u
  s = B.initial(B.Config{program,fs,800,508,scale})
  loop(n,win,program,fs,scale,0,0,s,Pix{0},[],[])

def run(+path: String, n: Nat) -> IO(Unit):
  +suffix : String = "/Contents/MacOS/Navegador"
  +bundle = String.ends_with(path,suffix)
  +root = String.take(path,Nat.sub(String.length(path),String.length(suffix))) ++ "/Contents/"
  fonts = Bool.pick(String,bundle,root ++ "Resources/","build/reader/")
  helper = Bool.pick(String,bundle,root ++ "Helpers/Rede","build/web/Rede")
  do IO<Unit>:
    fs : F.Fonts <- F.prepared(fonts)
    win : Window <- IO.try(Window,Window.open("Navegador",800,560))
    sized : Window <- Window.limits(win,380,292,1440,960)
    pair : Window & U32 <- Window.scale(sized,True{})
    start(pair,helper,fs,n)

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case path <> "smoke" <> Nil{}:
      run(path,4n)
    case path <> tail:
      run(path,4294967295n)
    case _:
      IO.die(Unit,2,"Missing executable path")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
