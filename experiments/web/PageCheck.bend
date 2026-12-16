# Opt-in live smoke tests. Keep site contents and images out of the repo.
import Base
import ./Browser.bend as B
import ./BrowseCheck.bend as T
import ./ExternalCheck.bend as X
import ./ImageCheck.bend as I
import ../navigation/Layout.bend as L
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M
import ../../../UniiBots/native/window/Png.bend as PNG

def visible(l: L.Layout) -> Bool:
  L.Layout{F.Page{left,h,rows},links,n} = l
  Bool.not(List.is_empty(&2,F.Line,rows))

def capture(name: String, address: String, +fs: F.Fonts) -> IO(Unit):
  +cfg : B.Config = B.Config{"build/inline/Rede",fs,800,508,2}
  do IO<Unit>:
    +start : Nat <- IO.now()
    typed : B.State <- T.batch([Text{address},Key{13,True{}}],B.initial(cfg),cfg)
    +first : B.State <- T.wait(2000n,typed,cfg)
    Q.assert(visible(I.layout(first)),"empty document")
    preview : Nat <- IO.now()
    styled : B.State <- X.wait(750n,Bool.not(B.queued(first)),first,cfg)
    +done : B.State <- I.wait(3600n,True{},styled,cfg)
    +frame : Image <- IO.pure(Image,T.image(done,fs))
    stop : Nat <- IO.now()
    IO.print(B.current(T.page(done)) ++ " document " ++ U32.show(M.elapsed(preview,start))
      ++ " ms, settled " ++ U32.show(M.elapsed(stop,start)) ++ " ms, links " ++ U32.show(L.count(I.layout(done)))
      ++ ", CSS update " ++ U32.show(Bool.to_u32(B.refreshed(T.page(done)))) ++ ", image revision " ++ U32.show(I.revision(done)))
    PNG.Png.save("build/inline/" ++ name ++ ".png",frame,2048,1600,1120)

def run(args: List<String>, fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> "example" <> Nil{}: capture("example","https://example.com/",fs)
    case _ <> "iana" <> Nil{}: capture("iana","https://www.iana.org/",fs)
    case _ <> "guide" <> Nil{}: capture("guide","https://www.w3.org/MarkUp/Guide/",fs)
    case _ <> "png" <> Nil{}: capture("png","https://www.w3.org/Graphics/PNG/",fs)
    case _ <> "news" <> Nil{}: capture("news","https://news.ycombinator.com/",fs)
    case _: IO.die(Unit,1,"Choose example, iana, guide, png or news")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    run(args,fs)
