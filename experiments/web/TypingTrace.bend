# Replay typing without a window. Keep the previous frame and run cache,
# just as the app does. Only the final pixel comparison is a full redraw.
import Base
import ./Browser.bend as B
import ./View.bend as V
import ./Events.bend as E
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M

def check(frame: V.Frame, ref: V.Frame) -> IO(Unit):
  V.Frame{a,i} = frame
  V.Frame{b,j} = ref
  Q.assert(U32.is_zero(Q.diff(11n,a,b,0,0,1600,1120)),"typed address differs from full redraw")

def report(name: String, start: Nat, +ready: Nat, end: Nat) -> IO(Unit):
  IO.print(name ++ " " ++ U32.show(M.elapsed(ready,start)) ++ " " ++ U32.show(M.elapsed(end,ready)))

def type_keys(text: String, +state: B.State, frame: V.Frame, +fs: F.Fonts) -> IO(Unit):
  match text frame:
    case SNil{} last: check(last,V.draw(state,fs,2,1600,1120,True{},[]))
    case SCon{c,tail} V.Frame{old,runs}:
      do IO<Unit>:
        start : Nat <- IO.now()
        +s : B.State <- IO.pure(B.State,E.type_text(SCon{c,""},state))
        ready : Nat <- IO.now()
        next : V.Frame <- IO.pure(V.Frame,V.edit(state,old,s,fs,2,1600,1120,runs))
        end : Nat <- IO.now()
        report("key",start,ready,end)
        type_keys(tail,s,next,fs)

def replay(text: String) -> IO(Unit):
  do IO<Unit>:
    start : Nat <- IO.now()
    +fs : F.Fonts <- F.prepared("build/reader/")
    +s : B.State <- IO.pure(B.State,B.initial(B.Config{"build/web/Rede",fs,800,508,2}))
    ready : Nat <- IO.now()
    frame : V.Frame <- IO.pure(V.Frame,V.draw(s,fs,2,1600,1120,False{},[]))
    end : Nat <- IO.now()
    report("home",start,ready,end)
    type_keys(text,s,frame,fs)

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> "letters" <> Nil{}: replay("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa")
    case _ <> "url" <> Nil{}: replay("https://www.exemplo.com/página?q=ação&item=Wi_17")
    case _ <> "long" <> Nil{}: replay("https://www.exemplo.com/página?q=ação&item=Wi_17&origem=browser&conteudo=endereços-e-imagens&ordem=recente")
    case _: IO.die(Unit,1,"expected letters, url or long")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(args)
