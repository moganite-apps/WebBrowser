# Windowless replay of the captured news page. Keep the same link, slot,
# dimensions and gallery revision when replacing the logo by a flat tile.
import Base
import ./SvgReplay.bend as Replay
import ./SvgPageCheck.bend as Page
import ./PhotoScrollBench.bend as Gallery
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as Test
import ./Browser.bend as B
import ./Content.bend as Content
import ./View.bend as V
import ./WebLayout.bend as W
import ./WebPaint.bend as Paint
import ./Scroll.bend as S
import ./Gallery.bend as G
import ./Photo.bend as T
import ./Blit.bend as Blit
import ./Regions.bend as Regions
import ./StyleBench.bend as Bench
import ../navigation/History.bend as H
import ../navigation/Pages.bend as D
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Review.bend as Review
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q

def ms(a: Nat, b: Nat) -> String:
  " " ++ U32.show(M.elapsed(b,a))

def flat(xs: List<&2,T.Slot>, s: B.State) -> IO(B.State):
  match xs:
    case T.Slot{T.Asset{url,18,18,+bg},x,y} <> Nil{}:
      key : T.Asset = T.Asset{url,18,18,bg}
      IO.pure(B.State,I.inject(s,[G.prepare(key,x,y,Some{Pix{bg}})]))
    case _: IO.die(B.State,1,"expected the 18 px logo")

def load(name: String, +s: B.State) -> IO(B.State):
  match name:
    case "flat": flat(I.slots(s),s)
    case other: Replay.enable(other,s)

def marks(s: B.State) -> List<&2,W.Mark>:
  match s:
    case B.State{B.Page{m,W.Paper{d,W.Styled{z,ms,f,slots},g},l,r,u},mode,cmd}: ms
    case _: []

def overlap(+xs: List<&2,W.Mark>, prev: List<&2,R.Run>, runs: List<&2,R.Run>, +a: U32, +b: U32, band: S.Band) -> Bool:
  S.Band{img,size,delta,lo,hi} = band
  +l = (lo + 1024 : U32)
  +r = (hi + 1024 : U32)
  S.safe(prev,Paint.within(xs,a,(a + 509 : U32)),b,b,(b + 509 : U32),l,r)
    && S.safe(runs,Paint.within(xs,b,(b + 509 : U32)),b,a,(a + 509 : U32),l,r)

def body(ok: Bool, +band: S.Band, idx: Regions.Index) -> Image:
  match ok:
    case True{}: S.render(5n,3,band,S.exposed(band,idx),0,0,1600,1120)
    case False{}: V.area(5n,False{},idx,0,0,1600,1120)

def show(coverage: S.Coverage, s: B.State, img: Image) -> Image:
  match coverage:
    case S.Icon{}: V.overlay(s,img,2,1600,1120)
    case _: img

def visible(coverage: S.Coverage) -> U32:
  match coverage:
    case S.Icon{}: 1
    case S.TextOnly{}: 0
    case _: 2

def verify(check: Bool, s: B.State, fs: F.Fonts, frame: V.Frame) -> IO(Unit):
  match check:
    case False{}: IO.pure(Unit,Unit{})
    case True{}: Gallery.finish(True{},s,fs,frame)

# Instrument the fixed 2x, 14 px, text or single icon path. Verify it
# separately so a reference frame never affects the measured process.
def steps(n: Nat, +s: B.State, +cfg: B.Config, +fs: F.Fonts, frame: V.Frame, +i: U32, last: Nat, +check: Bool) -> IO(Unit):
  match n frame:
    case 0n f:
      do IO<Unit>:
        end : V.Frame <- I.measured(f)
        Q.assert(F32.is_eq(H.scroll(Test.history(s)),0.0),"unexpected position")
    case 1n+k V.Frame{+old,+prev}:
      dy = Bool.pick(F32,((i % 32) < 16 : U32),(0.0 - 14.0 : F32),14.0)
      do IO<Unit>:
        +a : Nat <- IO.now()
        +next : B.State <- Gallery.move(s,cfg,dy)
        +p : U32 = F32.to_u32(H.scroll(Test.history(s)))
        +q : U32 = F32.to_u32(H.scroll(Test.history(next)))
        +coverage : S.Coverage <- IO.pure(S.Coverage,S.visible(next,1120))
        Q.assert(V.same_bar(s,next) && V.reuse(s,next) && U32.is_eq(I.revision(s),I.revision(next))
          && U32.is_eq((W.sub(p,q) + W.sub(q,p) : U32),7) && (visible(coverage) < 2 : U32),"unexpected path")
        +b : Nat <- IO.now()
        +runs : List<&2,R.Run> <- IO.pure(List<&2,R.Run>,V.prepare(next,2,1120,prev))
        +c : Nat <- IO.now()
        +band : S.Band = S.Band{old,2048,((q - p) * 2 : U32),(120 + W.sub(p,q) * 2 : U32),(1104 - W.sub(q,p) * 2 : U32)}
        +ok : Bool <- IO.pure(Bool,overlap(marks(next),prev,runs,p,q,band))
        +d : Nat <- IO.now()
        idx : Regions.Index <- IO.pure(Regions.Index,V.indexed(next,2,1600,1120,runs))
        +e : Nat <- IO.now()
        img : Image <- IO.pure(Image,body(ok,band,idx))
        +f : Nat <- IO.now()
        pixels : Image <- IO.pure(Image,show(coverage,next,img))
        +g : Nat <- IO.now()
        +result : V.Frame <- IO.pure(V.Frame,V.Frame{V.seam(11n,Blit.quadrants(old),Blit.quadrants(pixels),104,2048),runs})
        +end : Nat <- IO.now()
        IO.print("phase " ++ U32.show(q) ++ " " ++ U32.show(visible(coverage)) ++ " " ++ U32.show(Bool.to_u32(ok))
          ++ ms(last,a) ++ ms(a,b) ++ ms(b,c) ++ ms(c,d) ++ ms(d,e) ++ ms(e,f) ++ ms(f,g) ++ ms(g,end))
        verify(check,next,fs,result)
        steps(k,next,cfg,fs,result,(i + 1 : U32),end,check)

def dispatch(mode: String, loaded: B.State, cfg: B.Config, fs: F.Fonts, frame: V.Frame, now: Nat) -> IO(Unit):
  match mode:
    case "time": Page.walk(128n,loaded,cfg,fs,frame,0,now)
    case "trace": steps(128n,loaded,cfg,fs,frame,0,now,False{})
    case "check": steps(32n,loaded,cfg,fs,frame,0,now,True{})
    case _: IO.die(Unit,1,"expected time, trace or check")

def run(+name: String, mode: String, +fs: F.Fonts) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,800,508,2}
  +url : String = "https://news.ycombinator.com/"
  file = Bool.pick(String,String.eq(name,"prior"),"prior","current")
  do IO<Unit>:
    Q.assert(List.contains(~String,~String.eq,["prior","current","flat"],name),"unknown page")
    f : File <- IO.try(File,File.open("build/svg/" ++ file ++ ".reply","r"))
    pair : File & Result<&1,&1,U32 & String,String> <- File.read(f,524288)
    s : String <- Review.close(pair)
    reply : Content.Reply = Content.decode(String.lines(String.trim(s)))
    p : B.State <- IO.pure(B.State,B.land(reply,Test.page(B.initial(cfg)),H.visit(H.start(),D.Web{url}),cfg,False{}))
    +loaded : B.State <- load(name,p)
    frame : V.Frame <- IO.pure(V.Frame,Bench.draw(loaded,fs,[]))
    now : Nat <- IO.now()
    dispatch(mode,loaded,cfg,fs,frame,now)

def start(args: List<String>, fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> name <> mode <> Nil{}: run(name,mode,fs)
    case _: IO.die(Unit,1,"expected prior, current or flat and a mode")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    start(args,fs)
