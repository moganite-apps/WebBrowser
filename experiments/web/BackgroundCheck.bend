# Headless checks. The "site" mode uses the actual browser state machine,
# both child processes and a local copy of a responsive two-logo page.
import Base
import ./CalcPageCheck.bend as Prior
import ./VariableBench.bend as Bench
import ./MediaBench.bend as M
import ./Browser.bend as B
import ./Photo.bend as T
import ./BrowseCheck.bend as Test
import ./ImageCheck.bend as I
import ./PhotoScrollCheck.bend as Photos
import ./ExternalCheck.bend as External
import ./StyledHtml.bend as H
import ./Cascade.bend as C
import ./Sheets.bend as X
import ./StyleBench.bend as Draw
import ../navigation/Layout.bend as L
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG
import bend-kit-url@0.4.1.0/url.bend as U

def one(xs: List<&2,T.Slot>, path: String, w: U32, h: U32) -> Bool:
  match xs:
    case T.Slot{T.Asset{src,a,b,bg},x,y} <> Nil{}:
      String.ends_with(src,path) && U32.is_eq(a,w) && U32.is_eq(b,h)
    case _: False{}

def no_image(css: String, html: String, cfg: B.Config) -> Bool:
  s = I.open("<style>div{width:64px;height:28px;background-image:url(A.svg);" ++ css ++ "}</style><body>"
    ++ "<div>" ++ html ++ "</div><p>End</p></body>",cfg)
  List.is_empty(&2,T.Slot,I.slots(s))

def rules(+fs: F.Fonts) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,800,508,2}
  +body : String = "<body><a href='/next'><div><span>Hidden</span></div></a><p>End</p></body>"
  +css : String = "div{width:64px;height:28px;background-image:url('Logo.SVG?V=2')!important;background-image:none}"
    ++ "div span{display:none}@media(width>1000px){div{width:450px;height:175px;background:url(/wide.svg)!important}}"
  +s = I.open("<base href='/Folder/'><style>" ++ css ++ "</style>" ++ body,cfg)
  +url : U.Abs = U.Abs{"https","site.test",443,"/page/"}
  +sheet : U.Abs = U.Abs{"https","site.test",443,"/styles/theme.css"}
  +doc = H.parse(url,"<link rel='stylesheet' href='/theme.css'>" ++ body)
  +late = String.repeat("x{}",128n) ++ "@media print{div{background-image:url(print.png)!important}}" ++ css
  +rows = H.render(doc,[X.Sheet{"https://site.test/theme.css",C.linked(sheet,late)}])
  +flex = C.linked(sheet,String.repeat("x{}",128n) ++ "div{display:flex}@media(width<=1000px){div{flex-direction:column}}")
  +node : List<&2,C.Node> = [C.Node{"div","",[],False{}}]
  do IO<Unit>:
    Q.assert(U32.is_eq(C.get(C.collect(C.active(flex,1000),node),"flex-direction",1),3)
      && U32.is_eq(C.get(C.collect(C.active(flex,1001),node),"flex-direction",1),1),"late responsive direction")
    Q.assert(one(I.slots(s),"https://httpbin.org/Folder/Logo.SVG?V=2",64,28) && U32.is_eq(L.count(I.layout(s)),1),"base, case, hidden child, important and link")
    Q.assert(one(I.slots(M.reflow(s,fs,1000)),"Logo.SVG?V=2",64,28)
      && one(I.slots(M.reflow(s,fs,1001)),"/wide.svg",450,175),"responsive size and URL")
    Q.assert(String.contains(rows,"https://site.test/styles/Logo.SVG?V=2") && Bool.not(String.contains(rows,"print.png")),"final sheet URL, media and late paint rules")
    Q.assert(no_image("background:#fff","",cfg) && no_image("background-image:none","",cfg)
      && no_image("display:none","",cfg) && no_image("width:1px;height:1px","",cfg),"resets, hidden box and tracker")
    Q.assert(no_image("background-image:url(https://elsewhere.test/b.png)","",cfg)
      && no_image("background-image:url(//elsewhere.test/b.svg)","",cfg),"same origin")
    Q.assert(Bool.not(no_image("","Visible",cfg) || no_image("","<a href='/ok'>Visible</a>",cfg)),"text and links allow background images")
    IO.print("PASS CSS image selection, visibility, priority, URL bases and budgets")

def site_config(fs: F.Fonts, w: U32) -> B.Config:
  B.Config{"build/bg/Rede",fs,w,508,2}

def capture(+s: B.State, +fs: F.Fonts, +w: U32, +rev: U32) -> IO(B.State):
  +cfg = site_config(fs,w)
  +before = B.resized(s,cfg)
  +wide = (w > 1000 : U32)
  do IO<B.State>:
    +ready : B.State <- I.wait(1000n,B.pending(before),before,cfg)
    IO.print("slots " ++ Nat.show(List.length(&2,T.Slot,I.slots(ready))) ++ " loaded " ++ U32.show(I.revision(ready)))
    Q.assert(one(I.slots(ready),".svg",Bool.pick(U32,wide,450,128),Bool.pick(U32,wide,175,50)),"active slot " ++ U32.show(w))
    Q.assert(U32.is_eq(I.revision(ready),rev),"unexpected fetch count " ++ U32.show(w))
    Q.assert(M.same_links(L.links(I.layout(before)),L.links(I.layout(ready))),"image shifted links")
    PNG.Png.save("build/bg/iana-" ++ U32.show(w) ++ ".png",Test.pixels(M.paint(ready,fs,w)),2048,(w * 2 : U32),1120)
    IO.print("width " ++ U32.show(w) ++ " links " ++ U32.show(L.count(I.layout(ready))) ++ " loads " ++ U32.show(rev))
    return ready

def site(url: String, +fs: F.Fonts) -> IO(Unit):
  +cfg = site_config(fs,800)
  do IO<Unit>:
    typed : B.State <- Test.batch([Text{url},Key{13,True{}}],B.initial(cfg),cfg)
    +first : B.State <- Test.wait(2000n,typed,cfg)
    Q.assert(U32.is_zero(I.revision(first)) && B.queued(first),"first paint before external sheet")
    +styled : B.State <- External.wait(750n,False{},first,cfg)
    Q.assert(B.refreshed(Test.page(styled)),"linked stylesheet missing")
    +small : B.State <- capture(styled,fs,800,1)
    Photos.compare(styled,small,fs,Draw.draw(styled,fs,[]))
    Photos.sample(small,fs,1600,1120,2,Photos.roundtrip(14.0))
    a : B.State <- capture(small,fs,1000,1)
    +b : B.State <- capture(a,fs,1001,2)
    Photos.sample(b,fs,2002,1120,2,Photos.roundtrip(14.0))
    c : B.State <- capture(b,fs,380,2)
    d : B.State <- capture(c,fs,800,2)
    IO.print("PASS both responsive backgrounds, cache reuse and 64 full-frame comparisons")

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> "site" <> url <> Nil{}:
      do IO<Unit>:
        fonts : F.Fonts <- F.prepared("build/reader/")
        site(url,fonts)
    case _ <> Nil{}:
      do IO<Unit>:
        fs : F.Fonts <- F.prepared("build/reader/")
        rules(fs)
        Prior.main()
    case other: Bench.run(other)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(args)
