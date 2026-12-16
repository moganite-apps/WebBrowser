# Compare every physical pixel, including the toolbar. The default suite
# is self-contained. "captured" also checks the saved PNG and JPEG tiles.
import Base
import ./Browser.bend as B
import ./View.bend as V
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as T
import ./Scroll.bend as S
import ./ScrollCheck.bend as Check
import ./PhotoScrollBench.bend as Gallery
import ../navigation/Paint.bend as P
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q

def roundtrip(+dy: F32) -> List<&2,F32>:
  Check.path(16n,(0.0 - dy : F32),Check.path(16n,dy,[]))

def mixed() -> List<&2,F32>:
  [(0.0 - 2.0 : F32),(0.0 - 14.0 : F32),(0.0 - 16.0 : F32),(0.0 - 48.0 : F32),
   (0.0 - 128.0 : F32),(0.0 - 142.0 : F32),(0.0 - 6.5 : F32),(0.0 - 248.0 : F32),
   14.0,2.0,16.0,48.0,128.0,142.0,6.5,248.0,(0.0 - 900.0 : F32),900.0]

def sample(+s: B.State, +fs: F.Fonts, +w: U32, +h: U32, +u: U32, steps: List<&2,F32>) -> IO(Unit):
  cfg : B.Config = B.Config{"",fs,(w / u : U32),P.height(h,u),u}
  Check.cycle(steps,s,V.draw(s,fs,u,w,h,False{},[]),cfg,fs,w,h,u)

def compare(+before: B.State, +after: B.State, +fs: F.Fonts, frame: V.Frame) -> IO(Unit):
  V.Frame{old,runs} = frame
  got = S.draw(True{},V.same_bar(before,after),before,old,after,fs,2,1600,1120,True{},runs)
  ref = V.draw(after,fs,2,1600,1120,False{},[])
  Q.assert(U32.is_zero(Q.diff(11n,T.pixels(got),T.pixels(ref),0,0,1600,1120)),"stale gallery pixels")

# A worker result and scroll can arrive together. An empty cache before
# the move must not leave a placeholder in the middle of the photograph.
def arrival(+s: B.State, +fs: F.Fonts, cfg: B.Config) -> IO(Unit):
  do IO<Unit>:
    +moved : B.State <- B.control(T.page(s),Scroll{240.0,300.0,0.0,(0.0 - 14.0 : F32)},cfg,False{})
    +loaded : B.State = I.inject(moved,I.ready(I.slots(moved)))
    Q.assert(Bool.not(U32.is_eq(I.revision(s),I.revision(loaded))),"unchanged revision")
    compare(s,loaded,fs,V.draw(s,fs,2,1600,1120,True{},[]))

def synthetic(+fs: F.Fonts) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,800,508,2}
  +s = I.open(Gallery.markup(True{}),cfg)
  +loaded = I.inject(s,I.ready(I.slots(s)))
  +narrow = I.open(Gallery.markup(True{}),B.Config{"",fs,439,339,2})
  do IO<Unit>:
    arrival(s,fs,cfg)
    sample(s,fs,1600,1120,2,mixed())
    sample(loaded,fs,1600,1120,2,roundtrip(14.0))
    sample(loaded,fs,1600,1120,2,roundtrip(128.0))
    sample(loaded,fs,800,560,1,mixed())
    sample(I.inject(narrow,I.ready(I.slots(narrow))),fs,879,783,2,mixed())
    IO.print("PASS gallery arrival, empty cache, repeated images, partial edges, jumps and 1x fallback")

def captured(+fs: F.Fonts) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,800,508,2}
  do IO<Unit>:
    +s : B.State <- Gallery.load(True{},cfg)
    sample(s,fs,1600,1120,2,roundtrip(14.0))
    sample(s,fs,1600,1120,2,roundtrip(16.0))
    sample(s,fs,1600,1120,2,roundtrip(128.0))
    sample(s,fs,1600,1120,2,mixed())
    IO.print("PASS captured PNG and JPEG on every move")

def run(args: List<String>, fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> "captured" <> Nil{}: captured(fs)
    case _: synthetic(fs)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    run(args,fs)
