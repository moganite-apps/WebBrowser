# Native startup and immediate input. Print only after the window closes.
import Base
import ./Browser.bend as B
import ./KeyTrace.bend as K
import ./View.bend as V
import ../reader/Flow.bend as F
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q

type Stages is Data:
  Stages{entry: Nat, fonts: Nat, opened: Nat, sized: Nat, ready: Nat}

def delta(stop: Nat, start: Nat) -> String:
  " " ++ U32.show(M.elapsed(stop,start))

def report(times: Stages, +opening: M.Sample, gap: U32, edit: M.Sample, +last: Nat, +closed: Nat) -> IO(Unit):
  Stages{+a,+b,+c,+d,+e} = times
  IO.print("start" ++ delta(b,a) ++ delta(c,b) ++ delta(d,c) ++ delta(e,d)
    ++ " " ++ U32.show(M.drawing(opening)) ++ " " ++ U32.show(M.presenting(opening))
    ++ " " ++ U32.show(M.other(opening)) ++ " " ++ U32.show(gap) ++ " " ++ K.row(edit)
    ++ delta(closed,last) ++ delta(closed,a))

def close(w: Window, times: Stages, opening: M.Sample, gap: U32, edit: M.Sample, last: Nat) -> IO(Unit):
  do IO<Unit>:
    Window.close(w)
    end : Nat <- IO.now()
    report(times,opening,gap,edit,last,end)

def renderer(kind: String) -> String:
  match kind:
    case "gap": "field"
    case "one": "field"
    case "warm": "field"
    case name: name

def after(kind: String, w: Window, frame: V.Frame, s: B.State, cfg: B.Config, fs: F.Fonts,
  times: Stages, opening: M.Sample, last: Nat) -> IO(Unit):
  match kind:
    case "smoke":
      K.idle(3n,w,frame,a => f => do IO<Unit>:
        +done : Nat <- IO.now()
        close(a,times,opening,M.elapsed(done,last),M.Sample{0,0,0,0},done))
    case +test:
      K.pause(test,w,frame,a => f =>
        K.key(a,f,s,cfg,fs,renderer(test),last,b => ret => next => end => gap => edit =>
          close(b,times,opening,gap,edit,end)))

def first(win: Window, +fs: F.Fonts, kind: String, start: Nat, fonts: Nat, opened: Nat) -> IO(Unit):
  +cfg : B.Config = B.Config{"build/web/Rede",fs,800,508,2}
  do IO<Unit>:
    sized : Nat <- IO.now()
    +s : B.State <- IO.pure(B.State,B.initial(cfg))
    +ready : Nat <- IO.now()
    frame : V.Frame <- IO.pure(V.Frame,V.draw(s,fs,2,1600,1120,False{},[]))
    K.submit(win,frame,ready,ready,w => prev => last => opening =>
      after(kind,w,prev,s,cfg,fs,Stages{start,fonts,opened,sized,ready},opening,last))

def run(args: List<String>, begin: Nat) -> IO(Unit):
  match args:
    case _ <> +kind <> Nil{}:
      do IO<Unit>:
        Q.assert(List.contains(~String,~String.eq,["smoke","field","one","gap","warm","repeat","hold","discard","full"],kind),"unknown trace")
        +fs : F.Fonts <- F.prepared("build/reader/")
        fonts : Nat <- IO.now()
        win : Window <- IO.try(Window,Window.open("Navegador",800,560))
        opened : Nat <- IO.now()
        limited : Window <- Window.limits(win,380,292,1440,960)
        pair : Window & U32 <- Window.scale(limited,True{})
        K.retina(pair,c => first(c,fs,kind,begin,fonts,opened))
    case _: IO.die(Unit,1,"choose a trace")

def main() -> IO(Unit):
  do IO<Unit>:
    begin : Nat <- IO.now()
    args : List<String> <- IO.args()
    run(args,begin)
