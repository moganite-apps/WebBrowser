# Windowless integration test. Reuse one worker result at every size.
import Base
import ./ExternalCheck.bend as External
import ./MediaRules.bend as Rules
import ./SelectorBench.bend as Atlas
import ./Browser.bend as B
import ./ImageCheck.bend as I
import ./BrowseCheck.bend as Test
import ./FlexCheck.bend as Flex
import ./PhotoScrollCheck.bend as Photos
import ./View.bend as V
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../navigation/History.bend as H
import ../navigation/Layout.bend as L
import ../redraw/Check.bend as Q
import ../../../UniiBots/native/window/Png.bend as PNG

def columns() -> String:
  "#rotas{grid-template-columns:1fr 1fr;gap:10px}body header.hero{padding:14px 24px}"

def compact() -> String:
  "#rotas{grid-template-columns:1fr;padding:0 14px}body header.hero{padding:12px 14px}"
    ++ "body h1{font-size:26px;line-height:34px}nav#guia{padding:8px 14px}"
    ++ "main#rotas article.trip{gap:4px;padding:12px}#guia .active{display:none}"

def base() -> String:
  "#rotas{grid-template-columns:repeat(3,1fr)}"

def atlas() -> String:
  "<style>" ++ base() ++ "@media (width < 720px){" ++ columns()
    ++ "}@media only screen and (max-width: 30em){" ++ compact() ++ "}</style>" ++ Atlas.guide(False{})

def reference(+w: U32) -> String:
  "<style>" ++ base() ++ Bool.pick(String,(w < 720 : U32),columns(),"")
    ++ Bool.pick(String,(w <= 480 : U32),compact(),"") ++ "</style>" ++ Atlas.guide(False{})

def draw(s: B.State, fs: F.Fonts, scale: U32, w: U32, h: U32) -> Image:
  Test.pixels(V.draw(s,fs,scale,w,h,True{},[]))

def compare(+state: B.State, +fs: F.Fonts, +w: U32, +h: U32, +u: U32) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,w,h,u}
  +pw = (w * u : U32)
  +ph = ((h + 52) * u : U32)
  +depth : Nat = 6n+R.depth(pw,ph)
  +actual = B.resized(state,cfg)
  target = I.open(reference(w),cfg)
  +image = draw(actual,fs,u,pw,ph)
  control = draw(target,fs,u,pw,ph)
  +name = U32.show(w) ++ "-" ++ U32.show(u)
  n = Bool.pick(U32,(w <= 480 : U32),6,7)
  do IO<Unit>:
    Q.assert(U32.is_eq(L.count(I.layout(actual)),n),"link count " ++ name)
    Q.assert(U32.is_zero(Q.diff(depth,image,control,0,0,pw,ph)),"static reference " ++ name)
    PNG.Png.save("build/media/atlas-" ++ name ++ ".png",image,U32.shln(1,depth),pw,ph)

def checks(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  html = "<style>body,a{margin:0;line-height:20px}nav{display:grid;grid-template-columns:1fr 1fr}"
    ++ "@media(width<=480px){.first{display:none}nav{grid-template-columns:1fr}}</style>"
    ++ "<body><nav><a class='first' href='/a'>One</a><a href='/b'>Two</a><a href='/c'>Three</a></nav></body>"
  +wide = I.open(html,cfg)
  +small : B.Config = B.Config{"",fs,380,508,2}
  +narrow = B.resized(wide,small)
  +layout = I.layout(narrow)
  do IO<Unit>:
    Q.assert(Flex.hit(I.layout(wide),410,0,2) && Flex.hit(layout,360,0,1) && Flex.hit(layout,360,21,2)
      && Flex.hit(layout,10,41,0) && U32.is_eq(L.count(layout),2),"hidden hit regions")
    +first : B.State <- Test.batch([Key{9,True{}}],wide,cfg)
    +second : B.State <- Test.batch([Key{9,True{}}],first,cfg)
    Q.assert(U32.is_zero(H.focus(Test.history(B.resized(first,small)))),"removed focus")
    +next : B.State = B.resized(second,small)
    Q.assert(U32.is_eq(H.focus(Test.history(next)),1)
      && U32.is_eq(H.focus(Test.history(B.resized(next,cfg))),2),"focus follows target")
    Q.assert(U32.is_eq(L.count(I.layout(B.resized(narrow,cfg))),3),"restore desktop")
    IO.print("PASS hit regions, keyboard target and round trip")

# More colors than the table can hold. Include inline spans and an
# extra row in the middle interval, then return to the original tree.
def shades(n: Nat) -> String:
  match n:
    case 0n: ""
    case 1n++k:
      +v = U32.show((52 - U32.from_nat(k) : U32))
      "<p style='color:rgb(" ++ v ++ ",40,70)'>Line " ++ v ++ " <a href='/" ++ v ++ "'>More</a></p>" ++ shades(k)

def many(css: String) -> String:
  "<style>body,p{margin:0;line-height:12px;font-size:10px}.extra{display:none}" ++ css
    ++ "</style><body><p class='extra'><a href='/extra'>Extra</a></p>" ++ shades(52n) ++ "</body>"

def palette_case(+state: B.State, +fs: F.Fonts, +w: U32, +middle: Bool) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,w,700,2}
  +actual = B.resized(state,cfg)
  css = Bool.pick(String,middle,".extra{display:block}a{color:green}","")
  ref = I.open(many(css),cfg)
  +pw = (2 * w : U32)
  image = draw(actual,fs,2,pw,1504)
  control = draw(ref,fs,2,pw,1504)
  do IO<Unit>:
    Q.assert(U32.is_eq(L.count(I.layout(actual)),Bool.pick(U32,middle,53,52)),"palette link count")
    Q.assert(U32.is_zero(Q.diff(11n,image,control,0,0,pw,1504)),"palette fallback " ++ U32.show(w))

def palette(+cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  html = many("@media (400px <= width < 700px){.extra{display:block}a{color:green}}")
  +s = I.open(html,cfg)
  do IO<Unit>:
    palette_case(s,fs,380,False{})
    palette_case(s,fs,560,True{})
    palette_case(s,fs,800,False{})
    IO.print("PASS ordinary styles beyond 48 entries, inline links, hidden rows and restored pixels")

def offline(+fs: F.Fonts) -> IO(Unit):
  do IO<Unit>:
    Rules.main()
    +cfg : B.Config = B.Config{"",fs,800,508,2}
    checks(cfg,fs)
    palette(cfg,fs)
    +s : B.State <- IO.pure(B.State,I.open(atlas(),cfg))
    compare(s,fs,800,540,2)
    compare(s,fs,720,560,1)
    compare(s,fs,719,700,1)
    compare(s,fs,560,725,2)
    compare(s,fs,481,780,2)
    compare(s,fs,480,800,2)
    compare(s,fs,380,865,2)
    compare(s,fs,380,508,1)
    Photos.sample(B.resized(s,B.Config{"",fs,380,508,1}),fs,380,560,1,Photos.mixed())
    Photos.sample(B.resized(s,B.Config{"",fs,560,508,2}),fs,1120,1120,2,Photos.mixed())
    IO.print("PASS 8 static references and 36 mixed scroll frames at 1x and 2x")

# Optional loopback probe. The fixture has two links. Embedded CSS hides
# the first up to 480 px and a linked sheet sets a two-column grid above it.
def local(program: String, +fs: F.Fonts) -> IO(Unit):
  +small : B.Config = B.Config{program,fs,380,508,2}
  +wide : B.Config = B.Config{"",fs,800,508,2}
  do IO<Unit>:
    state : B.State <- Test.batch([Text{"http://127.0.0.1:48391/width.html"},Key{13,True{}}],B.initial(small),small)
    +initial : B.State <- Test.wait(1500n,state,small)
    Q.assert(B.queued(initial) && U32.is_eq(L.count(I.layout(initial)),1),"first width")
    +loaded : B.State <- External.wait(900n,False{},B.resized(initial,wide),wide)
    Q.assert(B.refreshed(Test.page(loaded)) && Flex.hit(I.layout(loaded),410,0,2),"resize during fetch")
    +compact : B.State = B.resized(loaded,small)
    Q.assert(U32.is_eq(L.count(I.layout(compact)),1)
      && Flex.hit(I.layout(B.resized(compact,wide)),410,0,2),"cached widths")
    IO.print("PASS initial width, pending sheet and offline round trip")

def run(args: List<String>, fs: F.Fonts) -> IO(Unit):
  match args:
    case _ <> program <> Nil{}: local(program,fs)
    case _: offline(fs)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    fs : F.Fonts <- F.prepared("build/reader/")
    run(args,fs)
