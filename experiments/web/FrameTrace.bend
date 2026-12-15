# Split the first submission and scroll moves at the actual renderer boundaries.
# "compute" retains the previous Metal dispatch. "host" uses the same Bend
# node directly. The native window presents through Window.frame in both.
import Base
import ./View.bend as V
import ./Browser.bend as B
import ./Events.bend as E
import ./Photo.bend as T
import ./Gallery.bend as G
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as Test
import ../reader/Bench.bend as W
import ../reader/Paint.bend as R
import ../reader/Flow.bend as F
import ../navigation/History.bend as H
import ../navigation/Mobile.bend as Pixel
import ../navigation/Paint.bend as P
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Draw.bend as D

def ms(stop: Nat, start: Nat) -> String:
  " " ++ U32.show(M.elapsed(stop,start))

def pixels(host: Bool, cells: D.Cells) -> Image:
  match host:
    case True{}: V.pixels(5n,cells)
    case False{}: R.pixels(D.Frame.full(cells,5n,Pix{0}))

def close(win: Maybe<&1,Window>) -> IO(Unit):
  match win:
    case None{}: IO.pure(Unit,Unit{})
    case Some{w}: Window.close(w)

def show(win: Maybe<&1,Window>, img: Image, k: Maybe<&1,Window> -> IO(Unit)) -> IO(Unit):
  match win:
    case None{}:
      do IO<Unit>:
        stamp : U32 <- IO.pure(U32,Pixel.pixel(11n,img,800,700))
        Q.assert((stamp <= 16777215 : U32),"invalid pixel")
        k(None{})
    case Some{w}:
      do IO<Unit>:
        pair : Window & Image & List<Event> <- Window.frame(w,img)
        W.unpack(pair,handle => k(Some{handle}))

# The last interval includes the event check or a single offscreen sample.
def paint(+s: B.State, +fs: F.Fonts, old: List<&2,R.Run>, win: Maybe<&1,Window>, host: Bool,
  fast: Bool, label: String, +begin: Nat, +ready: Nat,
  k: Maybe<&1,Window> -> List<&2,R.Run> -> IO(Unit)) -> IO(Unit):
  do IO<Unit>:
    +runs : List<&2,R.Run> <- IO.pure(List<&2,R.Run>,V.prepare(s,2,1120,old))
    +glyph : Nat <- IO.now()
    ps : D.Prims <- IO.pure(D.Prims,V.commands(s,fs,2,1600,1120,runs))
    +scene : Nat <- IO.now()
    cells : D.Cells <- IO.pure(D.Cells,V.cells(fast,5n,ps,1600,1120))
    +built : Nat <- IO.now()
    base : Image <- IO.pure(Image,pixels(host,cells))
    +drawn : Nat <- IO.now()
    img : Image <- IO.pure(Image,V.overlay(s,base,2,1600,1120))
    +composed : Nat <- IO.now()
    show(win,img,w => do IO<Unit>:
      +end : Nat <- IO.now()
      IO.print(label ++ ms(end,begin) ++ ms(ready,begin) ++ ms(glyph,ready) ++ ms(scene,glyph)
        ++ ms(built,scene) ++ ms(drawn,built) ++ ms(composed,drawn) ++ ms(end,composed))
      k(w,runs))

def move(n: Nat, +s: B.State, +cfg: B.Config, +fs: F.Fonts, old: List<&2,R.Run>, win: Maybe<&1,Window>,
  +host: Bool, +dy: F32) -> IO(Unit):
  match n:
    case 0n:
      do IO<Unit>:
        close(win)
        Q.assert(U32.is_eq(I.revision(s),2) && F32.is_eq(H.scroll(Test.history(s)),0.0),"incomplete trace")
    case 1n+m:
      do IO<Unit>:
        IO.sleep(12)
        begin : Nat <- IO.now()
        moved : B.State <- B.control(Test.page(s),Scroll{240.0,300.0,0.0,dy},cfg,False{})
        +next : B.State <- B.tick(moved,cfg)
        ready : Nat <- IO.now()
        paint(next,fs,old,win,host,True{},"move " ++ U32.show(I.revision(s)) ++ " " ++ U32.show(I.revision(next)),
          begin,ready,w => runs => move(m,next,cfg,fs,runs,w,host,(0.0 - dy : F32)))

# Save the helper output once, then replay both versions from identical
# local bytes. These are ordinary packed tiles from the two fixture slots.
def save(pair: File & Result<&1,&1,U32 & String,Unit>) -> IO(Unit):
  (f,r) = pair
  do IO<Unit>:
    File.close(f)
    IO.pass(Unit,r)

def write(path: String, result: Result<&1,&1,U32 & String,U32 & (String & String)>) -> IO(Unit):
  match result:
    case Done{Tuple{0,Tuple{+raw,err}}}:
      do IO<Unit>:
        Q.assert(Bool.not(String.is_empty(raw)),"empty image response")
        f : File <- IO.try(File,File.open(path,"w"))
        out : File & Result<&1,&1,U32 & String,Unit> <- File.write(f,raw)
        save(out)
    case _: IO.die(Unit,1,"image worker failed")

def capture(path: String, key: T.Asset) -> IO(Unit):
  do IO<Unit>:
    r : Result<&1,&1,U32 & String,U32 & (String & String)> <- Process.run("build/web/Imagens",[],
      T.request("https://httpbin.org/",key),900000,8000)
    write(path,r)

def read(pair: File & Result<&1,&1,U32 & String,String>, +key: T.Asset, x: U32, y: U32) -> IO(G.Entry):
  (f,r) = pair
  do IO<G.Entry>:
    File.close(f)
    raw : String <- IO.pass(String,r)
    +img : Maybe<&2,Image> = T.done(T.read(T.side(key),raw))
    Q.assert(Bool.not(Maybe.is_none(&2,Image,img)),"invalid replay file")
    return G.prepare(key,x,y,img)

def load(path: String, key: T.Asset, x: U32, y: U32) -> IO(G.Entry):
  do IO<G.Entry>:
    f : File <- IO.try(File,File.open(path,"r"))
    pair : File & Result<&1,&1,U32 & String,String> <- File.read(f,900000)
    read(pair,key,x,y)

def seed(record: Bool, a: T.Asset, b: T.Asset) -> IO(Unit):
  match record:
    case False{}: IO.pure(Unit,Unit{})
    case True{}:
      do IO<Unit>:
        capture("build/web/trace-png.tile",a)
        capture("build/web/trace-jpeg.tile",b)

def fixture(xs: List<&2,T.Slot>, record: Bool, s: B.State) -> IO(B.State):
  match xs:
    case T.Slot{+a,x,y} <> T.Slot{+b,u,v} <> rest:
      do IO<B.State>:
        seed(record,a,b)
        one : G.Entry <- load("build/web/trace-png.tile",a,x,y)
        two : G.Entry <- load("build/web/trace-jpeg.tile",b,u,v)
        return B.State{B.carry(Test.page(s),G.State{[two,one],G.Rest{},2}),B.Reading{},False{}}
    case _: IO.die(B.State,1,"fixture needs two slots")

def compare(+s: B.State, +fs: F.Fonts, +fast: Bool, +u: U32) -> IO(Unit):
  +w = (800 * u : U32)
  +h = (560 * u : U32)
  +k = R.depth(w,h)
  +runs = V.prepare(s,u,h,[])
  ps = V.commands(s,fs,u,w,h,runs)
  ref = V.overlay(s,P.raster(fast && U32.is_eq(u,2),k,ps,w,h),u,w,h)
  got = Test.pixels(V.draw(s,fs,u,w,h,fast,[]))
  Q.assert(U32.is_zero(Q.diff(6n+k,ref,got,0,0,w,h)),"host and compute pixels differ")

# Native comparison retains the submitted image, exactly like the app.
# Keep the whole draw between two clocks to limit probe overhead.
def refresh(host: Bool, +before: B.State, +after: B.State, fs: F.Fonts, previous: V.Frame) -> V.Frame:
  match host previous:
    case True{} old: I.advance(before,after,fs,old)
    case False{} V.Frame{img,old}:
      +runs = V.prepare(after,2,1120,old)
      ps = V.commands(after,fs,2,1600,1120,runs)
      V.Frame{V.overlay(after,P.raster(True{},5n,ps,1600,1120),2,1600,1120),runs}

def returned(pair: Window & Image & List<Event>, runs: List<&2,R.Run>, k: Window -> V.Frame -> IO(Unit)) -> IO(Unit):
  (win,img,events) = pair
  W.guard(W.undisturbed(events),"interrupted native trace",win,w => k(w,V.Frame{img,runs}))

def submit(frame: V.Frame, win: Window, k: Window -> V.Frame -> IO(Unit)) -> IO(Unit):
  V.Frame{img,runs} = frame
  do IO<Unit>:
    pair : Window & Image & List<Event> <- Window.frame(win,img)
    returned(pair,runs,k)

def native(n: Nat, +s: B.State, +cfg: B.Config, +fs: F.Fonts, prev: V.Frame, win: Window, +host: Bool, +dy: F32) -> IO(Unit):
  match n:
    case 0n:
      do IO<Unit>:
        Window.close(win)
        Q.assert(U32.is_eq(I.revision(s),2) && F32.is_eq(H.scroll(Test.history(s)),0.0),"native trace")
    case 1n+m:
      do IO<Unit>:
        IO.sleep(12)
        +begin : Nat <- IO.now()
        moved : B.State <- B.control(Test.page(s),Scroll{240.0,300.0,0.0,dy},cfg,False{})
        +next : B.State <- B.tick(moved,cfg)
        +ready : Nat <- IO.now()
        frame : V.Frame <- IO.pure(V.Frame,refresh(host,s,next,fs,prev))
        +drawn : Nat <- IO.now()
        submit(frame,win,w => saved => do IO<Unit>:
          +end : Nat <- IO.now()
          IO.print("move 2 2" ++ ms(end,begin) ++ ms(ready,begin) ++ " 0 0 0" ++ ms(drawn,ready) ++ " 0" ++ ms(end,drawn))
          native(m,next,cfg,fs,saved,w,host,(0.0 - dy : F32)))

def start_native(win: Maybe<&1,Window>, +s: B.State, +cfg: B.Config, +fs: F.Fonts, +host: Bool) -> IO(Unit):
  match win:
    case None{}: IO.die(Unit,1,"expected native window")
    case Some{w}:
      +runs = V.prepare(s,2,1120,[])
      ps = V.commands(s,fs,2,1600,1120,runs)
      img = V.overlay(s,pixels(host,V.cells(True{},5n,ps,1600,1120)),2,1600,1120)
      submit(V.Frame{img,runs},w,handle => frame => native(120n,s,cfg,fs,frame,handle,host,(0.0 - 14.0 : F32)))

def verify_bar(+s: B.State, +next: B.State, +fs: F.Fonts, +u: U32) -> IO(Unit):
  +w = (800 * u : U32)
  +h = (560 * u : U32)
  +old = Test.pixels(V.draw(s,fs,u,w,h,True{},[]))
  ref = Test.pixels(V.draw(next,fs,u,w,h,True{},[]))
  got = Test.pixels(V.redraw(V.same_bar(s,next),old,next,fs,u,w,h,True{},[]))
  Q.assert(V.same_bar(s,next) && U32.is_zero(Q.diff(6n+R.depth(w,h),ref,got,0,0,w,h)),"toolbar pixels")

def check(n: Nat, +s: B.State, +cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  match n:
    case 0n: IO.print("PASS opening, typing, PNG and JPEG at 16 offsets")
    case 1n+m:
      do IO<Unit>:
        compare(s,fs,True{},1)
        compare(s,fs,True{},2)
        +next : B.State <- B.control(Test.page(s),Scroll{240.0,300.0,0.0,(0.0 - 14.0 : F32)},cfg,False{})
        verify_bar(s,next,fs,1)
        verify_bar(s,next,fs,2)
        check(m,next,cfg,fs)

def run_loaded(mode: String, +host: Bool, +cfg: B.Config, +fs: F.Fonts, win: Maybe<&1,Window>, +s: B.State) -> IO(Unit):
  match mode:
    case "capture": close(win)
    case "native": start_native(win,s,cfg,fs,host)
    case "check":
      +home = B.initial(cfg)
      do IO<Unit>:
        close(win)
        Q.assert(Bool.not(V.same_bar(home,s) || V.same_bar(s,home)),"editing must redraw controls")
        compare(home,fs,False{},2)
        compare(E.type_text("a",home),fs,True{},2)
        check(16n,s,cfg,fs)
    case _:
      do IO<Unit>:
        +t : Nat <- IO.now()
        paint(s,fs,[],win,host,True{},"loaded 2 2",t,t,w => runs =>
          move(120n,s,cfg,fs,runs,w,host,(0.0 - 14.0 : F32)))

def replay(+mode: String, +host: Bool, +cfg: B.Config, +fs: F.Fonts, win: Maybe<&1,Window>) -> IO(Unit):
  +first = I.open(I.sample(),cfg)
  do IO<Unit>:
    +loaded : B.State <- fixture(I.slots(first),String.eq(mode,"capture"),first)
    run_loaded(mode,host,cfg,fs,win,loaded)

def opened(mode: String, host: Bool, cfg: B.Config, fs: F.Fonts, win: Maybe<&1,Window>) -> IO(Unit):
  match mode:
    case "launch": close(win)
    case other: replay(other,host,cfg,fs,win)

def window(pair: Window & U32 & U32, +cfg: B.Config, +fs: F.Fonts, +host: Bool, mode: String,
  +start: Nat, +fonts: Nat, +created: Nat) -> IO(Unit):
  (win,w,h) = pair
  W.guard(U32.is_eq(w,1600) && U32.is_eq(h,1120),"expected 800 x 560 at 2x",win,handle => do IO<Unit>:
    +s : B.State <- IO.pure(B.State,B.initial(cfg))
    ready : Nat <- IO.now()
    paint(s,fs,[],Some{handle},host,False{},"open" ++ ms(fonts,start) ++ ms(created,fonts),start,ready,
      first => runs => do IO<Unit>:
        t : Nat <- IO.now()
        next : B.State <- IO.pure(B.State,E.type_text("a",s))
        typed : Nat <- IO.now()
        paint(next,fs,runs,first,host,True{},"type 0 0",t,typed,
          second => kept => opened(mode,host,cfg,fs,second))))

def scale(pair: Window & U32, cfg: B.Config, fs: F.Fonts, host: Bool, mode: String, start: Nat, fonts: Nat) -> IO(Unit):
  (win,u) = pair
  W.guard(U32.is_eq(u,2),"expected Retina",win,w => do IO<Unit>:
    created : Nat <- IO.now()
    size : Window & U32 & U32 <- Window.size(w)
    window(size,cfg,fs,host,mode,start,fonts,created))

def run(mode: String, +host: Bool, +cfg: B.Config, +fs: F.Fonts, start: Nat, fonts: Nat) -> IO(Unit):
  match mode:
    case "busy":
      do IO<Unit>:
        +first : B.State = I.open(I.sample(),cfg)
        +t : Nat <- IO.now()
        paint(first,fs,[],None{},host,True{},"preview 0 0",t,t,w => runs => do IO<Unit>:
          task : B.State <- B.tick(first,cfg)
          move(360n,task,cfg,fs,runs,w,host,(0.0 - 14.0 : F32)))
    case "replay": replay("replay",host,cfg,fs,None{})
    case "capture": replay("capture",host,cfg,fs,None{})
    case "check": replay("check",host,cfg,fs,None{})
    case +name:
      do IO<Unit>:
        Q.assert(String.eq(name,"launch") || String.eq(name,"native"),"unknown workload")
        win : Window <- IO.try(Window,Window.open("Navegador",800,560))
        limited : Window <- Window.limits(win,380,292,1440,960)
        pair : Window & U32 <- Window.scale(limited,True{})
        scale(pair,cfg,fs,host,name,start,fonts)

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> +backend <> mode <> Nil{}:
      do IO<Unit>:
        Q.assert(String.eq(backend,"host") || String.eq(backend,"compute"),"expected host or compute")
        start : Nat <- IO.now()
        +fs : F.Fonts <- F.prepared("build/reader/")
        fonts : Nat <- IO.now()
        run(mode,String.eq(backend,"host"),B.Config{"build/web/Rede",fs,800,508,2},fs,start,fonts)
    case _: IO.die(Unit,1,"expected backend and workload")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
