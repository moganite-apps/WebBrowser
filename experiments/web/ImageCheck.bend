# Exercise the production page protocol, image queue and renderer together.
# "live", "busy" and "settled" use httpbin. "site" uses W3C.
import Base
import ./Scroll.bend as ScrollPaint
import ./Blit.bend as Blit
import ./Gallery.bend as G
import ./Photo.bend as T
import ./Browser.bend as B
import ./BrowseCheck.bend as Test
import ./ExternalCheck.bend as External
import ./Content.bend as C
import ./StyledHtml.bend as Html
import ./StyleBench.bend as Bench
import ./WebLayout.bend as W
import ./View.bend as V
import ../navigation/History.bend as H
import ../navigation/Pages.bend as D
import ../navigation/Layout.bend as L
import ../navigation/Mobile.bend as Pixel
import ../reader/Flow.bend as F
import ../reader/Paint.bend as Paint
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG
import bend-kit-url@0.4.1.0/url.bend as U

def sample() -> String:
  "<!doctype html><head><base href='/image/'><style>"
    ++ "body{margin:28px auto;max-width:620px;background:#fbfaf5;color:#183733;font-size:18px;line-height:26px}"
    ++ "h1{margin:12px 0;font-size:34px;line-height:44px}p{margin:12px 0}img{margin:4px auto}a{color:#086554}"
    ++ "</style></head><body><h1>Imagens na página</h1><a href='/next'><img width='112' height='112' alt='PNG' src='png'></a>"
    ++ "<p>Um PNG com link e uma fotografia em JPEG.</p><img width='240' height='178' alt='JPEG' src='jpeg'>"
    ++ "<img src='/hidden' hidden><img src='/pixel' width='1' height='1'><img src='/none' style='display:none'>"
    ++ "<img src='https://cdn.test/other.png' alt=''><img src='spacer.gif' alt=''>"
    ++ Bench.paragraphs(12n,"N") ++ "<img src='later.png' alt='Later'></body>"

def open(html: String, +cfg: B.Config) -> B.State:
  data = Html.read(U.Abs{"https","httpbin.org",443,"/"},html)
  +url : String = "https://httpbin.org/"
  B.land(C.decode(String.lines("OK\t" ++ url ++ "\n" ++ data)),Test.page(B.initial(cfg)),H.visit(H.start(),D.Web{url}),cfg,False{})

def slots(s: B.State) -> List<&2,T.Slot>:
  B.State{B.Page{m,W.Paper{d,c,g},l,r,u},mode,cmd} = s
  W.slots(c)

def layout(s: B.State) -> L.Layout:
  B.State{B.Page{m,i,l,r,u},mode,cmd} = s
  l

def place(xs: List<&2,T.Slot>, +l: L.Layout) -> Bool:
  match xs:
    case T.Slot{T.Asset{one,112,112,bg},+x,+y} <> T.Slot{T.Asset{two,240,178,c},a,b} <> T.Slot{T.Asset{three,w,h,d},i,+j} <> Nil{}:
      +top = U32.to_f32((y + 52 : U32))
      String.eq(one,"https://httpbin.org/image/png") && String.eq(two,"https://httpbin.org/image/jpeg")
        && String.eq(three,"https://httpbin.org/image/later.png") && (j > 508 : U32) && U32.is_eq(L.link_at(l,U32.to_f32(x),top,0),1)
        && U32.is_zero(L.link_at(l,U32.to_f32((x + 112 : U32)),top,0))
    case _: False{}

def inject(s: B.State, xs: List<&2,G.Entry>) -> B.State:
  B.State{B.Page{m,W.Paper{d,c,g},l,r,u},mode,cmd} = s
  B.State{B.Page{m,W.Paper{d,c,G.State{xs,G.Rest{},1}},l,r,u},mode,cmd}

def pattern(n: Nat) -> Image:
  match n:
    case 0n: Qua{Pix{16711680},Pix{65280},Pix{255},Pix{16777215}}
    case 1n+m:
      +v = pattern(m)
      Qua{v,v,v,v}

def ready(xs: List<&2,T.Slot>) -> List<&2,G.Entry>:
  match xs:
    case T.Slot{a,x,y} <> T.Slot{b,i,j} <> rest: [G.prepare(a,x,y,Some{pattern(6n)}),G.prepare(b,i,j,Some{pattern(7n)})]
    case _: []

def exact(xs: List<&2,T.Slot>, +frame: Image, +u: U32, +depth: Nat) -> Bool:
  match xs:
    case T.Slot{k,+x,+y} <> tail:
      +left = (x * u : U32)
      +top = ((52 + y) * u : U32)
      U32.is_eq(Pixel.pixel(depth,frame,left,top),16711680)
        && U32.is_eq(Pixel.pixel(depth,frame,(left + u : U32),top),65280)
        && U32.is_eq(Pixel.pixel(depth,frame,left,(top + u : U32)),255)
        && Bool.not(U32.is_eq(Pixel.pixel(depth,frame,(left + 112 * u : U32),top),16711680))
    case _: False{}

def revision(s: B.State) -> U32:
  G.version(B.gallery(Test.page(s)))

def waiting(s: B.State, key: T.Asset, ch: Chan(G.Entry)) -> B.State:
  B.State{B.Page{m,W.Paper{d,c,g},l,r,u},mode,cmd} = s
  B.State{B.Page{m,W.Paper{d,c,G.State{[],G.Waiting{key,ch},0}},l,r,u},mode,cmd}

def stale(s: B.State, +key: T.Asset, +cfg: B.Config) -> IO(Unit):
  do IO<Unit>:
    ch : Chan(G.Entry) <- IO.fork(G.Entry,IO.pure(G.Entry,G.Entry{key,Some{Blit.Bitmap{Pix{0},0,0}}}))
    back : B.State <- B.control(Test.page(waiting(s,key,ch)),Key{63234,True{}},cfg,False{})
    +next : B.State <- B.tick(back,cfg)
    Q.assert(U32.is_zero(revision(next)) && String.is_empty(B.current(Test.page(next))) && Bool.not(B.pending(next)),"stale bitmap")

def offline(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  +s = open(sample(),cfg)
  +xs = slots(s)
  +loaded = inject(s,ready(xs))
  +k : T.Asset = T.Asset{"https://httpbin.org/image/png",112,112,16777215}
  +big : T.Asset = T.Asset{"https://httpbin.org/image/jpeg",384,256,0}
  +e : G.Entry = G.Entry{big,Some{Blit.Bitmap{Pix{0},0,0}}}
  do IO<Unit>:
    stale(s,k,cfg)
    Q.assert(B.pending(open("<body><img src='/photo.png' alt='A'></body>",cfg)),"image without CSS")
    Q.assert(Bool.not(B.pending(open("<body><p>Text</p><img src='https://other.test/s.png'></body>",cfg))),"third-party image")
    Q.assert(B.pending(s) && place(xs,layout(s)),"image geometry or link")
    Q.assert(place(slots(loaded),layout(loaded)) && V.reuse(s,loaded) && Bool.not(V.same(s,loaded)),"unstable layout or frame")
    Q.assert(Nat.is_eq(List.length(&2,T.Slot,G.visible(xs,0,508)),2n),"offscreen image")
    Q.assert(Maybe.is_none(&2,T.Slot,G.next([T.Slot{k,0,0}],[G.Entry{k,None{}}])),"retrying failure")
    Q.assert(G.fits([e,e],0,0) && Bool.not(G.fits([e,e,e],0,0)),"pixel budget")
    Q.assert(exact(xs,Test.pixels(V.draw(loaded,fs,1,800,560,True{},[])),1,10n),"1x pixels")
    Q.assert(exact(xs,Test.image(loaded,fs),2,11n),"2x pixels")
    +moved : B.State <- B.control(Test.page(loaded),Scroll{240.0,300.0,0.0,(0.0 - 284.0 : F32)},cfg,False{})
    Q.assert(U32.is_zero(Q.diff(11n,Test.image(moved,fs),Test.image(inject(moved,[]),fs),0,0,1600,104)),"toolbar clipping")
    +home : B.State <- B.control(Test.page(loaded),Key{63234,True{}},cfg,False{})
    Q.assert(U32.is_zero(revision(home)) && Bool.not(B.pending(home)),"history retained image cache")
    IO.print("PASS visible images, layout, links, pixels, memory and Back")
    External.run(False{},fs,cfg)

def wait(n: Nat, pending: Bool, s: B.State, +cfg: B.Config) -> IO(B.State):
  match n pending:
    case _ False{}: IO.pure(B.State,s)
    case 0n _: IO.die(B.State,1,"images timeout")
    case 1n+m _:
      do IO<B.State>:
        IO.sleep(10)
        +next : B.State <- B.tick(s,cfg)
        wait(m,B.pending(next),next,cfg)

def live(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  do IO<Unit>:
    +t : Nat <- IO.now()
    +first : B.State = open(sample(),cfg)
    runs : List<&2,Paint.Run> <- Bench.check(Bench.draw(first,fs,[]))
    +preview : Nat <- IO.now()
    +task : B.State <- B.tick(first,cfg)
    Q.assert(V.same(first,task) && B.pending(task),"worker changed first paint")
    +loaded : B.State <- wait(1800n,True{},task,cfg)
    +end : Nat <- IO.now()
    Q.assert(U32.is_eq(revision(loaded),2) && place(slots(loaded),layout(loaded)),"live PNG/JPEG")
    IO.print("preview " ++ U32.show(M.elapsed(preview,t)) ++ " ms, both images " ++ U32.show(M.elapsed(end,t)) ++ " ms")
    PNG.Png.save("build/web/images.png",Test.image(loaded,fs),2048,1600,1120)

def trace(tiles: Bool, +cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  do IO<Unit>:
    +start : Nat <- IO.now()
    +s : B.State = open(sample(),cfg)
    +parsed : Nat <- IO.now()
    runs : List<&2,Paint.Run> <- Bench.check(Bench.draw(s,fs,[]))
    +painted : Nat <- IO.now()
    state : B.State <- IO.pure(B.State,Bool.pick(B.State,tiles,inject(s,ready(slots(s))),s))
    before : Nat <- IO.now()
    end : B.State <- Bench.scroll(16n,state,fs,cfg,runs,before)
    IO.print("load " ++ U32.show(M.elapsed(parsed,start)) ++ " paint " ++ U32.show(M.elapsed(painted,parsed)) ++ " back 0")

def site(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  do IO<Unit>:
    typed : B.State <- Test.batch([Text{"https://www.w3.org/Graphics/PNG/"},Key{13,True{}}],B.initial(cfg),cfg)
    +first : B.State <- Test.wait(2000n,typed,cfg)
    IO.print("document slots " ++ Nat.show(List.length(&2,T.Slot,slots(first))))
    +styled : B.State <- External.wait(750n,Bool.not(B.queued(first)),first,cfg)
    +loaded : B.State <- wait(3600n,True{},styled,cfg)
    IO.print("loaded " ++ U32.show(revision(loaded)))
    Q.assert((revision(loaded) > 0 : U32),"W3C PNG")
    PNG.Png.save("build/web/w3c.png",Test.image(loaded,fs),2048,1600,1120)

# Keep exactly the previous frame, as returned by Window.frame in the app.
def advance(+s: B.State, +next: B.State, fs: F.Fonts, previous: V.Frame) -> V.Frame:
  V.Frame{img,runs} = previous
  kept = Bool.pick(List<&2,Paint.Run>,V.reuse(s,next),runs,[])
  ScrollPaint.draw(True{},V.same_bar(s,next),s,img,next,fs,2,1600,1120,True{},kept)

def measured(+frame: V.Frame) -> IO(V.Frame):
  do IO<V.Frame>:
    runs : List<&2,Paint.Run> <- Bench.check(frame)
    return frame

# Alternate seven-point moves so both images remain on screen. Poll the
# actual channel each frame, including the frames receiving a new bitmap.
def move(n: Nat, +s: B.State, +cfg: B.Config, +fs: F.Fonts, frame: V.Frame, +dy: F32) -> IO(B.State):
  match n:
    case 0n: IO.pure(B.State,s)
    case 1n+m:
      do IO<B.State>:
        IO.sleep(12)
        +begin : Nat <- IO.now()
        moved : B.State <- B.control(Test.page(s),Scroll{240.0,300.0,0.0,dy},cfg,False{})
        +next : B.State <- B.tick(moved,cfg)
        kept : V.Frame <- measured(advance(s,next,fs,frame))
        +now : Nat <- IO.now()
        IO.print("move " ++ U32.show(revision(s)) ++ " " ++ U32.show(revision(next)) ++ " " ++ U32.show(M.elapsed(now,begin)))
        move(m,next,cfg,fs,kept,(0.0 - dy : F32))

def busy(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  +first = open(sample(),cfg)
  do IO<Unit>:
    frame : V.Frame <- measured(Bench.draw(first,fs,[]))
    task : B.State <- B.tick(first,cfg)
    moved : B.State <- move(360n,task,cfg,fs,frame,(0.0 - 14.0 : F32))
    +done : B.State <- wait(1800n,True{},moved,cfg)
    Q.assert(U32.is_eq(revision(done),2) && F32.is_eq(H.scroll(Test.history(done)),0.0),"scroll with active downloads")

# Give both workers the same number of moves with both bitmaps visible.
# Start after loading to keep fetch, decode and acceptance out of the trace.
def settled(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  do IO<Unit>:
    +start : Nat <- IO.now()
    +first : B.State = open(sample(),cfg)
    runs : List<&2,Paint.Run> <- Bench.check(Bench.draw(first,fs,[]))
    preview : Nat <- IO.now()
    IO.print("preview " ++ U32.show(M.elapsed(preview,start)))
    task : B.State <- B.tick(first,cfg)
    +loaded : B.State <- wait(1800n,True{},task,cfg)
    Q.assert(U32.is_eq(revision(loaded),2) && place(slots(loaded),layout(loaded)),"expected two settled images")
    kept : V.Frame <- measured(Bench.draw(loaded,fs,runs))
    +done : B.State <- move(120n,loaded,cfg,fs,kept,(0.0 - 14.0 : F32))
    Q.assert(U32.is_eq(revision(done),2) && F32.is_eq(H.scroll(Test.history(done)),0.0),"settled scroll")

def run(args: List<String>, +cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> "busy" <> Nil{}: busy(cfg,fs)
    case _ <> "settled" <> Nil{}: settled(cfg,fs)
    case _ <> "site" <> Nil{}: site(cfg,fs)
    case _ <> "live" <> Nil{}: live(cfg,fs)
    case _ <> "blank" <> Nil{}: trace(False{},cfg,fs)
    case _ <> "tiles" <> Nil{}: trace(True{},cfg,fs)
    case _ <> Nil{}: offline(cfg,fs)
    case xs: Bench.run(Bench.choose(xs),cfg,fs)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    +fs : F.Fonts <- F.prepared("build/reader/")
    run(args,B.Config{"build/web/Rede",fs,800,508,2},fs)
