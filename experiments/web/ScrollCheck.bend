# Exercise scroll in both directions against a fresh independent render.
# Fractional rows, jumps and non-wheel batches must remain lossless.
import Base
import ./Scroll.bend as S
import ./View.bend as V
import ./Browser.bend as B
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as T
import ./StyleBench.bend as Bench
import ../navigation/Paint.bend as P
import ../reader/Paint.bend as R
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Draw.bend as D

def cycle(steps: List<&2,F32>, +s: B.State, frame: V.Frame, +cfg: B.Config, +fs: F.Fonts,
  +w: U32, +h: U32, +u: U32) -> IO(Unit):
  match steps frame:
    case Nil{} _: IO.pure(Unit,Unit{})
    case dy <> tail V.Frame{img,runs}:
      do IO<Unit>:
        +next : B.State <- B.control(T.page(s),Scroll{120.0,170.0,0.0,dy},cfg,False{})
        +got : V.Frame <- IO.pure(V.Frame,S.draw(True{},V.same_bar(s,next),s,img,next,fs,u,w,h,True{},runs))
        ref : Image <- IO.pure(Image,T.pixels(V.draw(next,fs,u,w,h,False{},[])))
        Q.assert(U32.is_zero(Q.diff(6n+R.depth(w,h),T.pixels(got),ref,0,0,w,h)),"scrolled pixels differ")
        cycle(tail,next,got,cfg,fs,w,h,u)

def path(n: Nat, +dy: F32, rest: List<&2,F32>) -> List<&2,F32>:
  match n:
    case 0n: rest
    case 1n+m: dy <> path(m,dy,rest)

def sample(html: String, +fs: F.Fonts, +w: U32, +h: U32, +u: U32, deltas: List<&2,F32>) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,(w / u : U32),P.height(h,u),u}
  +s = I.open(html,cfg)
  cycle(deltas,s,V.draw(s,fs,u,w,h,False{},[]),cfg,fs,w,h,u)

def main() -> IO(Unit):
  do IO<Unit>:
    +fs : F.Fonts <- F.prepared("build/reader/")
    +loop : List<&2,F32> = path(16n,(0.0 - 128.0 : F32),path(16n,128.0,[]))
    +moves : List<&2,F32> = [(0.0 - 128.0 : F32),16.0,48.0,(0.0 - 32.0 : F32),14.0,1.5,(0.0 - 96.0 : F32),
      (0.0 - 720.0 : F32),128.0,256.0,512.0]
    +wheel : Event = Scroll{10.0,20.0,0.0,16.0}
    Q.assert(S.wheel(True{},wheel) && Bool.not(S.wheel(S.wheel(True{},Key{9,True{}}),wheel)),"mixed batch")
    +mask : D.Prims = D.PBlk{1024,1024,1,1,1,1,0.0,0.0,0.0,1.0,D.PNil{}}
    Q.assert(S.clear(mask,100,1128,1152) && Bool.not(S.clear(mask,101,1128,1152)),"overhanging mask")
    +short : List<&2,F32> = path(16n,(0.0 - 14.0 : F32),path(16n,14.0,[]))
    +mixed : List<&2,F32> = [(0.0 - 48.0 : F32),(0.0 - 2.0 : F32),(0.0 - 4.0 : F32),
      (0.0 - 6.0 : F32),(0.0 - 8.0 : F32),(0.0 - 10.0 : F32),(0.0 - 12.0 : F32),
      (0.0 - 14.0 : F32),(0.0 - 142.0 : F32),142.0,14.0,12.0,10.0,8.0,6.0,4.0,2.0,48.0]
    sample(Bench.fixture("inline"),fs,1600,1120,2,short)
    sample(Bench.fixture("table"),fs,1600,1120,2,short)
    sample(Bench.fixture("inline"),fs,878,782,2,mixed)
    sample(Bench.fixture("table"),fs,1446,998,2,mixed)
    sample(Bench.fixture("table"),fs,1600,1120,2,loop)
    sample(Bench.fixture("inline"),fs,1600,1120,2,loop)
    sample(Bench.fixture("inline"),fs,878,782,2,moves)
    sample(Bench.fixture("table"),fs,800,560,1,moves)
    sample(Bench.markup("<style>p{background:#efe8d7;text-decoration:underline;line-height:20px;font-size:20px}</style>","Ç"),fs,1446,998,2,moves)
    IO.print("PASS every visible pixel on four round trips, partial edges, all even offsets modulo 16, underlines and 1x fallback")
