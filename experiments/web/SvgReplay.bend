# Replay two saved document replies with the real logo in the second.
# Only dump mode also performs the pixel comparisons and saves a PNG.
import Base
import ./SvgPageCheck.bend as Page
import ./Browser.bend as B
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as Test
import ./Content.bend as Content
import ./PhotoScrollBench.bend as Gallery
import ./PhotoScrollCheck.bend as Photos
import ./StyleBench.bend as Bench
import ./View.bend as V
import ../navigation/History.bend as H
import ../navigation/Layout.bend as L
import ../navigation/Pages.bend as D
import ../reader/Flow.bend as F
import ../redraw/Review.bend as R
import ../redraw/Timing.bend as M
import ../../../UniiBots/native/window/Png.bend as PNG

def enable(name: String, +s: B.State) -> IO(B.State):
  match name:
    case "current": Page.load(I.slots(s),s,"y18")
    case _: IO.pure(B.State,s)

def check(dump: Bool, +name: String, +s: B.State, +fs: F.Fonts, cfg: B.Config, frame: V.Frame, now: Nat) -> IO(Unit):
  match dump:
    case True{}:
      do IO<Unit>:
        IO.print(name ++ " links " ++ U32.show(L.count(I.layout(s))) ++ " image " ++ U32.show(I.revision(s)))
        Photos.sample(s,fs,1600,1120,2,Photos.roundtrip(14.0))
        PNG.Png.save("build/svg/" ++ name ++ ".png",Test.pixels(frame),2048,1600,1120)
    case False{}: Page.walk(128n,s,cfg,fs,frame,0,now)

def saved(+name: String, +fs: F.Fonts, dump: Bool) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,800,508,2}
  +url : String = "https://news.ycombinator.com/"
  do IO<Unit>:
    f : File <- IO.try(File,File.open("build/svg/" ++ name ++ ".reply","r"))
    pair : File & Result<&1,&1,U32 & String,String> <- File.read(f,524288)
    s : String <- R.close(pair)
    +start : Nat <- IO.now()
    reply : Content.Reply = Content.decode(String.lines(String.trim(s)))
    +p : B.State <- IO.pure(B.State,B.land(reply,Test.page(B.initial(cfg)),H.visit(H.start(),D.Web{url}),cfg,False{}))
    +ready : Nat <- IO.now()
    first : V.Frame <- I.measured(Bench.draw(p,fs,[]))
    end : Nat <- IO.now()
    +loaded : B.State <- enable(name,p)
    result : V.Frame <- IO.pure(V.Frame,Bench.draw(loaded,fs,[]))
    now : Nat <- IO.now()
    IO.print("load " ++ U32.show(M.elapsed(ready,start)) ++ " paint " ++ U32.show(M.elapsed(end,ready)))
    check(dump,name,loaded,fs,cfg,result,now)

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> name <> "scroll" <> Nil{}: Gallery.main()
    case _ <> name <> mode <> Nil{}:
      do IO<Unit>:
        fs : F.Fonts <- F.prepared("build/reader/")
        saved(Bool.pick(String,String.eq(name,"current"),"current","prior"),fs,String.eq(mode,"dump"))
    case _: Page.main()

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(args)
