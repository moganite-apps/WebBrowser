# Compare an edit with resubmitting the returned image unchanged. No
# printing between opening the window and the end of the first edit.
import Base
import ./main.bend as App
import ./FrameTrace.bend as Trace
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as Test
import ../navigation/History.bend as H
import ../reader/Paint.bend as R
import ./View.bend as V
import ./Browser.bend as B
import ./Events.bend as E
import ../reader/Flow.bend as F
import ../reader/Bench.bend as W
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q

def row(s: M.Sample) -> String:
  M.Sample{a,b,c,d} = s
  U32.show(a) ++ " " ++ U32.show(b) ++ " " ++ U32.show(c) ++ " " ++ U32.show(d)

def received(pair: Window & Image & List<Event>, k: Window -> Image -> IO(Unit)) -> IO(Unit):
  (w,back,events) = pair
  W.guard(W.undisturbed(events),"interrupted key trace",w,handle => k(handle,back))

def sized(pair: Window & U32 & U32, k: Window -> IO(Unit)) -> IO(Unit):
  (win,w,h) = pair
  W.guard(U32.is_eq(w,1600) && U32.is_eq(h,1120),"expected 800 x 560 at 2x",win,k)

def retina(pair: Window & U32, k: Window -> IO(Unit)) -> IO(Unit):
  (win,u) = pair
  W.guard(U32.is_eq(u,2),"expected Retina",win,a => do IO<Unit>:
    dims : Window & U32 & U32 <- Window.size(a)
    sized(dims,k))

def checked(pair: Window & B.State & Bool & Bool, +old: B.State, k: Window -> B.State -> IO(Unit)) -> IO(Unit):
  (b,+s,quit,scroll) = pair
  W.guard(Bool.not(quit) && V.same_body(old,s) && V.reuse(old,s)
    && String.eq(E.value(s),E.value(old) ++ "a"),"edit changed page or lost key",b,c => k(c,s))

def submit(win: Window, frame: V.Frame, start: Nat, ready: Nat,
  k: Window -> V.Frame -> Nat -> M.Sample -> IO(Unit)) -> IO(Unit):
  V.Frame{img,runs} = frame
  do IO<Unit>:
    drawn : Nat <- IO.now()
    pair : Window & Image & List<Event> <- Window.frame(win,img)
    done : Nat <- IO.now()
    received(pair,handle => back => do IO<Unit>:
      +end : Nat <- IO.now()
      k(handle,V.Frame{back,runs},end,M.split(start,ready,drawn,done,end)))

# Match the app's existing 16 ms idle cadence. The gap control waits
# without submitting any extra frame. Neither wait is part of the edit.
def idle(n: Nat, win: Window, frame: V.Frame, k: Window -> V.Frame -> IO(Unit)) -> IO(Unit):
  match n frame:
    case 0n prev: k(win,prev)
    case 1n+m V.Frame{img,runs}:
      do IO<Unit>:
        dims : Window & U32 & U32 <- Window.size(win)
        sized(dims,a => do IO<Unit>:
          IO.sleep(16)
          pair : Window & Image & List<Event> <- Window.frame(a,img)
          received(pair,b => back =>
            idle(m,b,V.Frame{back,runs},k)))

# Keep the same frame ownership and run cache as the app. The parallel
# control calls the previous full-width field renderer directly.
def refresh(field: Bool, +old: B.State, +s: B.State, fs: F.Fonts, frame: V.Frame) -> IO(V.Frame):
  V.Frame{img,runs} = frame
  +idle = V.same(old,s)
  keep = Bool.pick(List<&2,R.Run>,V.reuse(old,s),runs,[])
  return_field = field && Bool.not(idle) && V.same_body(old,s)
  App.update(False{},old,idle,return_field,V.same_bar(old,s),img,keep,s,fs,2,1600,1120,True{})

def draw(mode: String, old: B.State, s: B.State, fs: F.Fonts, prev: V.Frame) -> IO(V.Frame):
  match mode prev:
    case "parallel" V.Frame{img,runs}:
      IO.pure(V.Frame,V.field(img,s,fs,2,1600,1120,runs))
    case "repeat" frame: IO.pure(V.Frame,frame)
    # Render the field but return the same pixels as the repeat control.
    case "discard" +frame:
      do IO<V.Frame>:
        discard : V.Frame <- refresh(True{},old,s,fs,frame)
        return frame
    case "hold" +frame:
      do IO<V.Frame>:
        discard : V.Frame <- refresh(False{},old,s,fs,frame)
        return frame
    case other frame: refresh(String.eq(other,"field"),old,s,fs,frame)

def key(win: Window, prev: V.Frame, +old: B.State, cfg: B.Config, fs: F.Fonts, +mode: String,
  last: Nat, k: Window -> V.Frame -> B.State -> Nat -> U32 -> M.Sample -> IO(Unit)) -> IO(Unit):
  do IO<Unit>:
    +start : Nat <- IO.now()
    size : Window & U32 & U32 <- Window.size(win)
    sized(size,a => do IO<Unit>:
      events : List<Event> = [Key{97,True{}},Text{"a"},Key{97,False{}}]
      pair : Window & B.State & Bool & Bool <- App.batch(events,(a,old),cfg,False{},True{})
      checked(pair,old,c => +s => do IO<Unit>:
        ready : Nat <- IO.now()
        frame : V.Frame <- draw(mode,old,s,fs,prev)
        submit(c,frame,start,ready,handle => ret => end => sample =>
          k(handle,ret,s,end,M.elapsed(start,last),sample))))

def more(n: Nat, win: Window, prev: V.Frame, s: B.State, +cfg: B.Config, +fs: F.Fonts,
  +mode: String, last: Nat) -> IO(Unit):
  match n:
    case 0n: Window.close(win)
    case 1n+m:
      idle(3n,win,prev,w => frame =>
        key(w,frame,s,cfg,fs,mode,last,a => ret => next => end => gap => edit => do IO<Unit>:
          IO.print("more " ++ U32.show(gap) ++ " " ++ row(edit))
          more(m,a,ret,next,cfg,fs,mode,end)))

def pause(kind: String, win: Window, frame: V.Frame, k: Window -> V.Frame -> IO(Unit)) -> IO(Unit):
  match kind:
    case "gap":
      do IO<Unit>:
        IO.sleep(64)
        k(win,frame)
    case "one": idle(1n,win,frame,k)
    case "warm": idle(8n,win,frame,k)
    case _: k(win,frame)

def scroll(n: Nat, +field: Bool, win: Window, prev: V.Frame, +s: B.State, +cfg: B.Config, +fs: F.Fonts,
  +dy: F32) -> IO(Unit):
  match n:
    case 0n:
      do IO<Unit>:
        Window.close(win)
        Q.assert(U32.is_eq(I.revision(s),2) && F32.is_eq(H.scroll(Test.history(s)),0.0),"native trace")
    case 1n+m:
      do IO<Unit>:
        IO.sleep(12)
        start : Nat <- IO.now()
        moved : B.State <- B.control(Test.page(s),Scroll{240.0,300.0,0.0,dy},cfg,False{})
        +next : B.State <- B.tick(moved,cfg)
        ready : Nat <- IO.now()
        frame : V.Frame <- refresh(field,s,next,fs,prev)
        submit(win,frame,start,ready,a => back => end => move => do IO<Unit>:
          IO.print("move " ++ row(move))
          scroll(m,field,a,back,next,cfg,fs,(0.0 - dy : F32)))

def finish(kind: String, mode: String, win: Window, frame: V.Frame, state: B.State,
  +cfg: B.Config, +fs: F.Fonts, last: Nat) -> IO(Unit):
  match kind:
    case "long": more(36n,win,frame,state,cfg,fs,mode,last)
    case "warm": more(12n,win,frame,state,cfg,fs,mode,last)
    case "scroll":
      do IO<Unit>:
        start : Nat <- IO.now()
        +first : B.State <- IO.pure(B.State,I.open(I.sample(),cfg))
        +loaded : B.State <- Trace.fixture(I.slots(first),False{},first)
        ready : Nat <- IO.now()
        page : V.Frame <- IO.pure(V.Frame,V.draw(loaded,fs,2,1600,1120,True{},[]))
        submit(win,page,start,ready,w => prev => end => shown => do IO<Unit>:
          IO.print("page " ++ row(shown))
          scroll(120n,True{},w,prev,loaded,cfg,fs,(0.0 - 14.0 : F32)))
    case _: Window.close(win)

def first(win: Window, +cfg: B.Config, +fs: F.Fonts, +mode: String, +kind: String, start: Nat) -> IO(Unit):
  do IO<Unit>:
    +s : B.State <- IO.pure(B.State,B.initial(cfg))
    ready : Nat <- IO.now()
    frame : V.Frame <- IO.pure(V.Frame,V.draw(s,fs,2,1600,1120,False{},[]))
    submit(win,frame,start,ready,w => prev => last => opening =>
      pause(kind,w,prev,handle => back =>
        key(handle,back,s,cfg,fs,mode,last,a => ret => next => end => gap => edit => do IO<Unit>:
          IO.print("first " ++ row(opening) ++ " " ++ U32.show(gap) ++ " " ++ row(edit))
          finish(kind,mode,a,ret,next,cfg,fs,end))))

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> +mode <> +kind <> Nil{}:
      do IO<Unit>:
        Q.assert(String.eq(mode,"parallel") || String.eq(mode,"full") || String.eq(mode,"field")
          || ((String.eq(mode,"repeat") || String.eq(mode,"hold") || String.eq(mode,"discard")) && String.eq(kind,"now")),"unknown renderer")
        Q.assert(String.eq(kind,"now") || String.eq(kind,"one") || String.eq(kind,"gap") || String.eq(kind,"warm")
          || String.eq(kind,"scroll") || String.eq(kind,"long"),"unknown timing")
        start : Nat <- IO.now()
        +fs : F.Fonts <- F.prepared("build/reader/")
        win : Window <- IO.try(Window,Window.open("Navegador",800,560))
        limited : Window <- Window.limits(win,380,292,1440,960)
        pair : Window & U32 <- Window.scale(limited,True{})
        retina(pair,c =>
          first(c,B.Config{"build/web/Rede",fs,800,508,2},fs,mode,kind,start))
    case _: IO.die(Unit,1,"expected renderer and timing")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    run(xs)
