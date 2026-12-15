# Offline by default. 'live' sends two user-like requests to the public IANA site.
import Base
import ./Browser.bend as B
import ./Content.bend as C
import ./Events.bend as E
import ./View.bend as V
import ../navigation/Pages.bend as D
import ../navigation/Layout.bend as L
import ../navigation/History.bend as H
import ../navigation/SessionCheck.bend as Test
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG

def page(s: B.State) -> B.Page:
  B.State{p,m,c} = s
  p

def history(s: B.State) -> H.History:
  B.history(page(s))

def batch(events: List<Event>, s: B.State, +cfg: B.Config) -> IO(B.State):
  match events:
    case Nil{}:
      IO.pure(B.State,s)
    case e <> tail:
      do IO<B.State>:
        out : B.State <- E.event(e,s,cfg)
        batch(tail,out,cfg)

def wait(n: Nat, s: B.State, +cfg: B.Config) -> IO(B.State):
  match n s:
    case _ B.State{p,B.Editing{edit,err},cmd}:
      IO.die(B.State,1,"load failed " ++ err)
    case _ B.State{p,B.Reading{},cmd}:
      IO.pure(B.State,B.State{p,B.Reading{},cmd})
    case 0n _:
      IO.die(B.State,1,"load timeout")
    case 1n+m state:
      do IO<B.State>:
        IO.sleep(10)
        next : B.State <- B.tick(state,cfg)
        wait(m,next,cfg)

def position(xs: List<&2,L.Box>, margin: U32, offset: F32) -> List<Event>:
  match xs:
    case Nil{}: []
    case L.Box{1,to,y,w,x,h} <> tail:
      left = (U32.to_f32((margin + x : U32)) + 4.0 : F32)
      top = (U32.to_f32(y) + 52.0 + U32.to_f32(h) / 2.0 - offset : F32)
      Test.click((left * 2.0 : F32),(top * 2.0 : F32))
    case other <> rest: position(rest,margin,offset)

def rect(+s: B.State) -> List<Event>:
  B.State{B.Page{m,i,+l,r,u},mode,cmd} = s
  position(L.links(l),L.left(L.page(l)),H.scroll(history(s)))

def pixels(frame: V.Frame) -> Image:
  V.Frame{img,runs} = frame
  img

def image(s: B.State, fs: F.Fonts) -> Image:
  pixels(V.draw(s,fs,2,1600,1120,True{},[]))

def read_only(s: B.State) -> Bool:
  match s:
    case B.State{page,B.Reading{},cmd}: True{}
    case _: False{}

def roundtrip(+s: B.State, +cfg: B.Config, +fs: F.Fonts, +name: String, +dest: String) -> IO(Unit):
  do IO<Unit>:
    Q.assert(read_only(s) && String.eq(E.value(s),name),"first address")
    +scrolled : B.State <- E.event(Scroll{500.0,400.0,0.0,(0.0 - 64.0 : F32)},s,cfg)
    clicked : B.State <- batch(rect(scrolled),scrolled,cfg)
    +target : B.State <- wait(2000n,clicked,cfg)
    Q.assert(String.eq(E.value(target),dest) && H.previous(history(target)),"click target")
    +back : B.State <- batch(Test.click(56.0,52.0),target,cfg)
    Q.assert(read_only(back),"Back used the network for " ++ E.value(back))
    Q.assert(String.eq(E.value(back),name) && H.following(history(back)),"Back route " ++ E.value(back))
    Q.assert(F32.is_eq(H.scroll(history(scrolled)),H.scroll(history(back))),"Back scroll " ++ F32.show(H.scroll(history(back))))
    Q.assert(U32.is_eq(H.focus(history(back)),1),"Back focus " ++ U32.show(H.focus(history(back))))
    +again : B.State <- batch(Test.click(136.0,52.0),back,cfg)
    Q.assert(read_only(again) && String.eq(E.value(again),dest),"Forward without network")
    PNG.Png.save("build/web/first.png",image(s,fs),2048,1600,1120)
    PNG.Png.save("build/web/second.png",image(target,fs),2048,1600,1120)
    PNG.Png.save("build/web/back.png",image(back,fs),2048,1600,1120)
    IO.print("PASS " ++ name ++ " -> " ++ dest ++ " -> Back and Forward, scroll and focus")

def live(+s: B.State, +cfg: B.Config, fs: F.Fonts) -> IO(Unit):
  do IO<Unit>:
    typed : B.State <- batch([Text{"www."},Text{"iana.org"},Key{13,True{}}],s,cfg)
    ready : B.State <- wait(2000n,typed,cfg)
    roundtrip(ready,cfg,fs,"https://www.iana.org/","https://www.iana.org/about")

def mode(s: B.State) -> B.Mode:
  B.State{p,m,c} = s
  m

def offline(+s: B.State, +cfg: B.Config, fs: F.Fonts) -> IO(Unit):
  +one : String = "https://site.test/a"
  +two : String = "https://site.test/b"
  +first_page = C.decode(String.lines("OK\t" ++ one ++ "\nT\tPrimeira página\nA\t" ++ two ++ "\tPróxima página\nP\tFim"))
  +target = C.decode(String.lines("OK\t" ++ two ++ "\nT\tSegunda página\nP\tOlá"))
  +next = H.visit(H.start(),D.Web{one})
  +initial = B.land(target,page(s),H.visit(H.start(),D.Web{two}),cfg,False{})
  +a = B.land(first_page,page(initial),next,cfg,False{})
  +failed = B.land(C.Problem{"Erro"},page(a),H.visit(next,D.Web{"https://bad.test/"}),cfg,False{})
  do IO<Unit>:
    +focused : B.State <- batch([Key{65591,True{}},Key{108,True{}},Key{65591,False{}},Text{"ab"},Key{63234,True{}},Text{"X"}],a,cfg)
    Q.assert(String.eq(E.value(focused),"aXb"),"select, type, cursor")
    +edited : B.State <- batch([Key{127,True{}},Key{63272,True{}}],focused,cfg)
    Q.assert(String.eq(E.value(edited),"a"),"delete")
    +bad : B.State <- batch([Text{"://invalid address"},Key{13,True{}}],edited,cfg)
    Q.assert(String.eq(B.current(page(bad)),one) && String.eq(V.message(mode(bad)),"Digite um endereço HTTP ou HTTPS válido."),"reject invalid address")
    restored : B.State <- E.event(Key{27,True{}},failed,cfg)
    Q.assert(String.eq(E.value(restored),one) && D.same(H.route(H.back(history(failed))),D.Index{}),"failed loads keep history")
    roundtrip(a,cfg,fs,one,two)

def online(args: List<String>) -> Bool:
  match args:
    case _ <> "live" <> Nil{}: True{}
    case _: False{}

def choose(args: List<String>, +fs: F.Fonts) -> IO(Unit):
  +cfg : B.Config = B.Config{"build/web/Rede",fs,800,508,2}
  +s = B.initial(cfg)
  do IO<Unit>:
    PNG.Png.save("build/web/start.png",image(s,fs),2048,1600,1120)
    Bool.pick(IO(Unit),online(args),live(s,cfg,fs),offline(s,cfg,fs))

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    choose(args,fs)
