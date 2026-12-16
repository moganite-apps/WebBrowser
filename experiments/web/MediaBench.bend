# A standalone static control describes exactly the
# same 72 links at 800 CSS px as the responsive stylesheet.
import Base
import ../navigation/Pages.bend as D
import ../navigation/History.bend as History
import ../redraw/Review.bend as R
import ./GridBench.bend as Grid
import ../navigation/Layout.bend as L
import ./Browser.bend as B
import ./Content.bend as C
import ./ImageCheck.bend as I
import ./StyleBench.bend as Bench
import ./BrowseCheck.bend as T
import ./FlexCheck.bend as Flex
import ./StyledHtml.bend as H
import ./View.bend as V
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q
import bend-kit-url@0.4.1.0/url.bend as U
import ./SelectorBench.bend as Prior
import ../reader/Flow.bend as F

def source(mode: String) -> String:
  cols : String = "main{grid-template-columns:repeat(3,1fr)}"
  adapt = "@media (width < 720px){main{grid-template-columns:1fr 1fr}}"
    ++ "@media only screen and (max-width: 30em){main{grid-template-columns:1fr}}"
  "<style>body,a{margin:0}main{display:grid;gap:4px}" ++ cols
    ++ Bool.pick(String,String.eq(mode,"fixed"),"",adapt)
    ++ "a{padding:8px;line-height:20px;background:#e2edf5;color:#1b3248}</style>"
    ++ "<body><main>" ++ Prior.links(72n) ++ "</main></body>"

# Run the same first-width path as the preview helper. In settled mode
# also prepare and apply all widths before walking the finished page.
def stage(settle: Bool, +html: String, +s: B.State, +cfg: B.Config, +fs: F.Fonts,
  frame: V.Frame, dump: Bool, name: String) -> IO(Unit):
  match settle:
    case False{}:
      do IO<Unit>:
        now : Nat <- IO.now()
        Prior.finish(dump,name,s,cfg,fs,frame,now)
    case True{}:
      do IO<Unit>:
        start : Nat <- IO.now()
        data : String = H.embedded(H.parse(U.Abs{"https","httpbin.org",443,"/"},html))
        reply : C.Reply = C.decode(String.lines("OK\thttps://httpbin.org/\n" ++ data))
        +next : B.State <- IO.pure(B.State,B.State{B.apply(T.page(s),reply,cfg),B.Reading{},False{}})
        ready : V.Frame <- I.measured(Bench.draw(next,fs,[]))
        end : Nat <- IO.now()
        Q.assert(B.refreshed(T.page(next)),"missing adaptive update")
        IO.print("prepare " ++ U32.show(M.elapsed(end,start)))
        now : Nat <- IO.now()
        Prior.finish(dump,name,next,cfg,fs,ready,now)

def opening(+html: String, dump: Bool, +name: String, +fs: F.Fonts) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,800,508,2}
  do IO<Unit>:
    +start : Nat <- IO.now()
    p : H.Preview = H.preview(H.parse(U.Abs{"https","httpbin.org",443,"/"},html),800)
    +s : B.State <- IO.pure(B.State,Flex.open("https://httpbin.org/",H.preview_rows(p),cfg))
    +ready : Nat <- IO.now()
    frame : V.Frame <- I.measured(Bench.draw(s,fs,[]))
    shown : Nat <- IO.now()
    IO.print("load " ++ U32.show(M.elapsed(ready,start)) ++ " paint " ++ U32.show(M.elapsed(shown,ready)))
    stage(String.eq(name,"settled"),html,s,cfg,fs,frame,dump,name)

# Compare 3/2/1 explicit columns with the existing auto-fit grid.
# Both contain the same 72 links. Keep only one state between resizes.
def reflow(s: B.State, fs: F.Fonts, w: U32) -> B.State:
  B.resized(s,B.Config{"",fs,w,508,2})

def paint(s: B.State, fs: F.Fonts, w: U32) -> V.Frame:
  V.draw(s,fs,2,(w * 2 : U32),1120,True{},[])

def equivalent(a: B.State, b: B.State, +fs: F.Fonts, +w: U32) -> IO(Unit):
  x = T.pixels(paint(reflow(a,fs,w),fs,w))
  y = T.pixels(paint(reflow(b,fs,w),fs,w))
  Q.assert(U32.is_zero(Q.diff(11n,x,y,0,0,(w * 2 : U32),1120)),"auto-fit reference " ++ U32.show(w))

def next_width(i: U32) -> U32:
  match i:
    case 0: 560
    case 1: 380
    case 2: 560
    case _: 800

def resize_run(fuel: Nat, +i: U32, s: B.State, +fs: F.Fonts) -> IO(Unit):
  match fuel:
    case 0n: Q.assert(U32.is_eq(L.count(I.layout(s)),72),"lost links after resize")
    case 1n+n:
      +w = next_width((i % 4 : U32))
      do IO<Unit>:
        +t : Nat <- IO.now()
        +next : B.State <- IO.pure(B.State,reflow(s,fs,w))
        frame : V.Frame <- I.measured(paint(next,fs,w))
        end : Nat <- IO.now()
        IO.print("step " ++ U32.show(M.elapsed(end,t)))
        resize_run(n,(i + 1 : U32),next,fs)

def resize_test(kind: String, mode: String, +fs: F.Fonts) -> IO(Unit):
  match mode:
    case "check":
      +cfg : B.Config = B.Config{"",fs,800,508,2}
      +a = I.open(Grid.page("grid"),cfg)
      +b = I.open(source("responsive"),cfg)
      do IO<Unit>:
        equivalent(a,b,fs,800)
        equivalent(a,b,fs,560)
        equivalent(a,b,fs,380)
        IO.print("PASS auto-fit and media results match at every replay width")
    case duration:
      cfg : B.Config = B.Config{"",fs,800,508,2}
      html = Bool.pick(String,String.eq(kind,"grid"),Grid.page("grid"),source("responsive"))
      count = Bool.pick(Nat,String.eq(duration,"short"),4n,128n)
      do IO<Unit>:
        +start : Nat <- IO.now()
        +s : B.State <- IO.pure(B.State,I.open(html,cfg))
        +ready : Nat <- IO.now()
        frame : V.Frame <- I.measured(paint(s,fs,800))
        end : Nat <- IO.now()
        IO.print("load " ++ U32.show(M.elapsed(ready,start)) ++ " paint " ++ U32.show(M.elapsed(end,ready)))
        resize_run(count,0,s,fs)

# For a saved pair of replies, compare the same page through each
# breakpoint, including link destinations and boxes below the fold.
def same_links(a: List<&2,L.Box>, b: List<&2,L.Box>) -> Bool:
  match a b:
    case Nil{} Nil{}: True{}
    case L.Box{i,to,y,w,x,h} <> xs L.Box{j,url,v,u,t,k} <> ys:
      U32.is_eq(i,j) && D.same(to,url) && U32.is_eq(y,v) && F32.is_eq(w,u)
        && U32.is_eq(x,t) && U32.is_eq(h,k) && same_links(xs,ys)
    case _ _: False{}

def saved(path: String, +cfg: B.Config) -> IO(B.State):
  do IO<B.State>:
    f : File <- IO.try(File,File.open(path,"r"))
    pair : File & Result<&1,&1,U32 & String,String> <- File.read(f,524288)
    s : String <- R.close(pair)
    reply : C.Reply = C.decode(String.lines(String.trim(s)))
    +p : B.State <- IO.pure(B.State,B.land(reply,T.page(B.initial(cfg)),History.visit(History.start(),D.Web{"https://news.ycombinator.com/"}),cfg,False{}))
    Q.assert((L.count(I.layout(p)) > 0 : U32),"no links in saved document")
    return p

def compare_saved(ws: List<&2,U32>, +a: B.State, +b: B.State, +fs: F.Fonts) -> IO(Unit):
  match ws:
    case Nil{}: IO.print("PASS all saved widths, pixels, links and hit boxes")
    case +w <> rest:
      +old = reflow(a,fs,w)
      +new = reflow(b,fs,w)
      +left = I.layout(old)
      +right = I.layout(new)
      x = T.pixels(paint(old,fs,w))
      y = T.pixels(paint(new,fs,w))
      do IO<Unit>:
        Q.assert(U32.is_eq(L.count(left),L.count(right)) && same_links(L.links(left),L.links(right)),"link change " ++ U32.show(w))
        Q.assert(U32.is_zero(Q.diff(11n,x,y,0,0,(w * 2 : U32),1120)),"saved pixels " ++ U32.show(w))
        IO.print("width " ++ U32.show(w) ++ " links " ++ U32.show(L.count(right)))
        compare_saved(rest,old,new,fs)

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> "compare" <> first <> second <> Nil{}:
      do IO<Unit>:
        +fs : F.Fonts <- F.prepared("build/reader/")
        +cfg : B.Config = B.Config{"",fs,800,508,2}
        a : B.State <- saved(first,cfg)
        b : B.State <- saved(second,cfg)
        compare_saved([800,299,300,380,560,750,751,800],a,b,fs)
    case _ <> "resize" <> kind <> mode <> Nil{}:
      do IO<Unit>:
        fs : F.Fonts <- F.prepared("build/reader/")
        resize_test(kind,mode,fs)
    case _ <> "width" <> +name <> mode <> Nil{}:
      do IO<Unit>:
        fs : F.Fonts <- F.prepared("build/reader/")
        opening(source(name),String.eq(mode,"dump"),name,fs)
    case rest: Prior.run(rest)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(args)
