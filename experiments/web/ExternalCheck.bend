# Offline fixtures by default. "live" drives the actual two-process IANA flow.
import Base
import ./Browser.bend as B
import ./BrowseCheck.bend as T
import ./Content.bend as C
import ./StyleBench.bend as Bench
import ./StyleViewCheck.bend as Styles
import ./Style.bend as S
import ./View.bend as V
import ./Events.bend as E
import ./SheetsCheck.bend as SheetsCheck
import ./CssCheck.bend as CssCheck
import ./HtmlCheck.bend as HtmlCheck
import ../navigation/History.bend as H
import ../navigation/Pages.bend as D
import ../navigation/Controls.bend as Controls
import ../reader/Flow.bend as F
import ../reader/Paint.bend as Paint
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M
import ../../../UniiBots/native/window/Png.bend as PNG

def wait(n: Nat, done: Bool, s: B.State, +cfg: B.Config) -> IO(B.State):
  match n done:
    case _ True{}: IO.pure(B.State,s)
    case 0n _: IO.die(B.State,1,"stylesheet timeout")
    case 1n+m _:
      do IO<B.State>:
        IO.sleep(10)
        +next : B.State <- B.tick(s,cfg)
        wait(m,Bool.not(B.queued(next)),next,cfg)

def linked() -> String:
  Bench.markup("<link rel='stylesheet' href='theme.css'>","N")

def delayed() -> IO(C.Reply):
  do IO<C.Reply>:
    IO.sleep(450)
    return Bench.reply(linked(),True{})

def pending(s: B.State, ch: Chan(C.Reply)) -> B.State:
  B.State{p,m,c} = s
  B.State{B.attach(p,B.Pending{ch,0n}),m,c}

def held(s: B.State) -> B.State:
  B.State{B.Page{Controls.Model{h,x,y,q},i,l,r,u},m,c} = s
  B.State{B.Page{Controls.Model{h,x,4,q},i,l,r,u},m,c}

def initial(+cfg: B.Config) -> B.State:
  one = H.visit(H.start(),D.Web{"https://site.test/one"})
  B.land(Bench.reply(linked(),False{}),T.page(B.initial(cfg)),one,cfg,False{})

def fallback(+cfg: B.Config) -> IO(Unit):
  +p = T.page(initial(cfg))
  bad = B.apply(p,C.Problem{"timeout"},cfg)
  wrong = B.apply(p,C.Loaded{"https://site.test/other",C.Styled{S.initial(),[]}},cfg)
  Q.assert(Bool.not(B.refreshed(bad) || B.refreshed(wrong)),"failed or mismatched reply")

def stale(+cfg: B.Config) -> IO(Unit):
  do IO<Unit>:
    job : Chan(C.Reply) <- IO.fork(C.Reply,IO.pure(C.Reply,Bench.reply(linked(),True{})))
    +home : B.State <- E.event(Key{63234,True{}},pending(initial(cfg),job),cfg)
    +next : B.State <- B.tick(home,cfg)
    Q.assert(Bool.not(B.queued(next)) && String.is_empty(B.current(T.page(next))),"stale reply on navigation")

def pixels(+fs: F.Fonts, +cfg: B.Config) -> IO(Unit):
  +url : String = "https://site.test/one"
  +one = H.visit(H.start(),D.Web{url})
  +seed = T.page(B.initial(cfg))
  +first = B.land(Bench.reply(linked(),False{}),seed,one,cfg,False{})
  +inline = B.land(Bench.reply(Bench.markup(Bench.sheet(),"N"),False{}),seed,one,cfg,False{})
  +styled = B.apply(T.page(first),Bench.reply(linked(),True{}),cfg)
  +settled : B.State = B.State{styled,B.Reading{},False{}}
  do IO<Unit>:
    Q.assert(B.refreshed(styled) && Bool.not(V.same(first,settled) || V.reuse(first,settled)),"invalidate frame and glyphs")
    Q.assert(U32.is_zero(Q.diff(11n,T.image(inline,fs),T.image(settled,fs),0,0,1600,1120)),"external pixels")

def offline(+fs: F.Fonts, +cfg: B.Config) -> IO(Unit):
  +first = initial(cfg)
  do IO<Unit>:
    +start : Nat <- IO.now()
    job : Chan(C.Reply) <- IO.fork(C.Reply,delayed())
    +ready : B.State = pending(first,job)
    runs : List<&2,Paint.Run> <- Bench.check(Bench.draw(ready,fs,[]))
    +paint : Nat <- IO.now()
    +moved : B.State <- Bench.scroll(4n,ready,fs,cfg,runs,paint)
    +after : Nat <- IO.now()
    Q.assert(B.queued(moved) && F32.is_eq(H.scroll(T.history(moved)),256.0),"scroll before CSS")
    IO.sleep(480)
    +deferred : B.State <- B.tick(moved,cfg)
    Q.assert(B.queued(deferred),"update during scroll")
    +down : B.State <- B.tick(held(ready),cfg)
    Q.assert(B.queued(down),"update during press")
    +resolved : B.State <- wait(200n,False{},deferred,cfg)
    +end : Nat <- IO.now()
    Q.assert(B.refreshed(T.page(resolved)) && (H.scroll(T.history(resolved)) > 0.0 : F32),"lost reading position")
    Q.assert(D.same(H.route(H.back(T.history(resolved))),D.Index{}),"extra history entry")
    IO.print("PASS delayed CSS, input and history. Preview " ++ U32.show(M.elapsed(paint,start))
      ++ " ms, four scroll steps by " ++ U32.show(M.elapsed(after,start)) ++ " ms, settled by " ++ U32.show(M.elapsed(end,start)) ++ " ms")

def live(+fs: F.Fonts, +cfg: B.Config) -> IO(Unit):
  do IO<Unit>:
    +start : Nat <- IO.now()
    typed : B.State <- T.batch([Text{"www.iana.org"},Key{13,True{}}],B.initial(cfg),cfg)
    +ready : B.State <- T.wait(2000n,typed,cfg)
    Q.assert(B.queued(ready),"IANA did not schedule a stylesheet")
    before : Image = T.image(ready,fs)
    +paint : Nat <- IO.now()
    +styled : B.State <- wait(700n,False{},ready,cfg)
    Q.assert(B.refreshed(T.page(styled)) && Bool.not(V.same(ready,styled) || V.reuse(ready,styled)),"IANA sheet was not applied")
    after : Image = T.image(styled,fs)
    +end : Nat <- IO.now()
    IO.print("IANA preview " ++ U32.show(M.elapsed(paint,start)) ++ " ms, styles " ++ U32.show(M.elapsed(end,start)) ++ " ms")
    PNG.Png.save("build/web/preview.png",before,2048,1600,1120)
    PNG.Png.save("build/web/linked.png",after,2048,1600,1120)
    T.roundtrip(styled,cfg,fs,"https://www.iana.org/","https://www.iana.org/about")

def run(online: Bool, +fs: F.Fonts, +cfg: B.Config) -> IO(Unit):
  match online:
    case True{}: live(fs,cfg)
    case False{}:
      do IO<Unit>:
        HtmlCheck.main()
        CssCheck.main()
        SheetsCheck.main()
        T.offline(B.initial(cfg),cfg,fs)
        Styles.offline(fs,cfg)
        fallback(cfg)
        stale(cfg)
        pixels(fs,cfg)
        offline(fs,cfg)

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    +fs : F.Fonts <- F.prepared("build/reader/")
    run(T.online(xs),fs,B.Config{"build/web/Rede",fs,800,508,2})
