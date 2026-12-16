# Replay an image result through the production decoder protocol and the
# viewport. No window, download or image worker is needed for this test.
import Base
import ./ImageCheck.bend as I
import ./Gallery.bend as G
import ./Photo.bend as T
import ./View.bend as V
import ./Browser.bend as B
import ./BrowseCheck.bend as Test
import ./StyleBench.bend as Bench
import ./PhotoScrollCheck.bend as Check
import ./PhotoScrollBench.bend as Gallery
import ./FrameTrace.bend as Trace
import ./Scroll.bend as S
import ../navigation/Layout.bend as L
import ../navigation/History.bend as H
import ../navigation/Mobile.bend as Pixel
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../redraw/Timing.bend as M

def page(ext: String, cfg: B.Config) -> B.State:
  I.open("<body><h1>Mapa do parque</h1><a href='/park'><img alt='Parque' width='96' height='96' src='mark."
    ++ ext ++ "'></a>" ++ Bench.paragraphs(24n,"M") ++ "</body>",cfg)

def load(xs: List<&2,T.Slot>, s: B.State, file: String) -> IO(B.State):
  match xs:
    case T.Slot{key,x,y} <> Nil{}:
      do IO<B.State>:
        item : G.Entry <- Trace.load("build/svg/" ++ file ++ ".tile",key,x,y)
        return I.inject(s,[item])
    case _: IO.die(B.State,1,"expected one image")

def mark(xs: List<&2,T.Slot>, +layout: L.Layout, +img: Image) -> Bool:
  match xs:
    case T.Slot{T.Asset{url,96,96,bg},+x,+y} <> Nil{}:
      +top = (y + 52 : U32)
      String.eq(url,"https://httpbin.org/mark.svg")
        && U32.is_eq(L.link_at(layout,U32.to_f32(x),U32.to_f32(top),0),1)
        && U32.is_zero(L.link_at(layout,U32.to_f32((x + 96 : U32)),U32.to_f32(top),0))
        && U32.is_eq(Pixel.pixel(11n,img,((x + 48) * 2 : U32),((top + 48) * 2 : U32)),16777215)
        && U32.is_eq(Pixel.pixel(11n,img,((x + 10) * 2 : U32),((top + 10) * 2 : U32)),32768)
    case _: False{}

# A single small icon crosses the top of the viewport in both directions.
# Use a non-uniform tile so a stale row cannot hide in a flat fill.
def icon(xs: List<&2,T.Slot>, s: B.State, fs: F.Fonts) -> IO(Unit):
  match xs:
    case T.Slot{+key,x,y} <> Nil{}:
      entry = G.prepare(key,x,y,Some{I.pattern(4n)})
      Check.sample(I.inject(s,[entry]),fs,1600,1120,2,Check.roundtrip(14.0))
    case _: IO.die(Unit,1,"expected a small icon")

def verify(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  +s = page("svg",cfg)
  +small = I.open("<body><img src='icon.svg' width='18' height='18'>" ++ Bench.paragraphs(24n,"M") ++ "</body>",cfg)
  do IO<Unit>:
    Q.assert(B.pending(I.open("<body><a href='/home'><img src='logo.svg?v=2' width='18' height='18'></a></body>",cfg)),"same-origin SVG")
    Q.assert(Bool.not(B.pending(I.open("<body><img src='https://other.test/logo.svg'></body>",cfg))),"third-party SVG")
    Q.assert(Bool.not(B.pending(I.open("<body><img src='hide.svg' hidden><img src='track.svg' width='1' height='1'></body>",cfg))),"hidden SVG or tracker")
    +loaded : B.State <- load(I.slots(s),s,"mark")
    Q.assert(mark(I.slots(loaded),I.layout(loaded),Test.image(loaded,fs)),"linked SVG or colors")
    Q.assert(V.reuse(s,loaded) && Bool.not(V.same(s,loaded)),"image invalidation")
    Check.compare(s,loaded,fs,Bench.draw(s,fs,[]))
    Check.sample(loaded,fs,1600,1120,2,Check.roundtrip(14.0))
    Check.sample(loaded,fs,800,560,1,Check.mixed())
    icon(I.slots(small),small,fs)
    IO.print("PASS linked SVG, arrival and 82 scroll frames")

def walk(n: Nat, +s: B.State, +cfg: B.Config, +fs: F.Fonts, f: V.Frame, +i: U32, last: Nat) -> IO(Unit):
  match n f:
    case 0n frame:
      do IO<Unit>:
        end : V.Frame <- I.measured(frame)
        Q.assert(F32.is_eq(H.scroll(Test.history(s)),0.0),"scroll position")
    case 1n+k V.Frame{img,runs}:
      d = Bool.pick(F32,((i % 32) < 16 : U32),(0.0 - 14.0 : F32),14.0)
      do IO<Unit>:
        +next : B.State <- Gallery.move(s,cfg,d)
        frame : V.Frame <- IO.pure(V.Frame,S.draw(True{},V.same_bar(s,next),s,img,next,fs,2,1600,1120,True{},runs))
        +now : Nat <- IO.now()
        IO.print("step " ++ U32.show(M.elapsed(now,last)))
        walk(k,next,cfg,fs,frame,(i + 1 : U32),now)

# Both extensions get exactly the same cached tile. Measure the first draw
# before inserting the result and start scrolling after the arrival draw.
def timed(ext: String, +cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  do IO<Unit>:
    +start : Nat <- IO.now()
    +s : B.State <- IO.pure(B.State,page(ext,cfg))
    +ready : Nat <- IO.now()
    first : V.Frame <- I.measured(Bench.draw(s,fs,[]))
    shown : Nat <- IO.now()
    +loaded : B.State <- load(I.slots(s),s,"mark")
    +frame : V.Frame <- IO.pure(V.Frame,Bench.draw(loaded,fs,[]))
    +now : Nat <- IO.now()
    IO.print("load " ++ U32.show(M.elapsed(ready,start)) ++ " paint " ++ U32.show(M.elapsed(shown,ready)))
    walk(128n,loaded,cfg,fs,frame,0,now)

def run(args: List<String>, +fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> "png" <> Nil{}: timed("png",B.Config{"",fs,800,508,2},fs)
    case _ <> "svg" <> Nil{}: timed("svg",B.Config{"",fs,800,508,2},fs)
    case _: verify(B.Config{"",fs,800,508,2},fs)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    run(args,fs)
