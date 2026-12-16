# Same trace and fixture can run against the unstyled reader revision.
import Base
import ../navigation/Mobile.bend as Pixel
import ./Browser.bend as B
import ./Content.bend as C
import ./StyledHtml.bend as H
import ./Sheets.bend as X
import ./Cascade.bend as Rules
import ./View.bend as V
import ../navigation/History.bend as History
import ../navigation/Pages.bend as D
import ../reader/Flow.bend as F
import ../reader/Paint.bend as R
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q
import bend-kit-url@0.4.1.0/url.bend as U

def paragraphs(n: Nat, +s: String) -> String:
  match n:
    case 0n: ""
    case 1n++m:
      "<p class='copy'>A page with text and a second line of words to measure the cost of reading, wrapping and scrolling. " ++ s ++ Nat.show(m) ++ "</p>" ++ paragraphs(m,s)

def markup(css: String, seed: String) -> String:
  "<!doctype html><head>" ++ css ++ "</head><body><h1>One day by the sea</h1><a href='/two'>Next page</a>" ++ paragraphs(48n,seed) ++ "</body>"

def css() -> String:
  "body{margin:26px auto;max-width:620px;background:#fbfaf5;color:#293840;font-size:18px;line-height:29px} h1{font-size:44px;line-height:56px;margin:10px 0 0;color:#142933}a{font-weight:bold;color:#005e54;font-size:22px;line-height:35px;margin-top:18px}p.copy{margin:15px 0 0}"

def sheet() -> String:
  "<style>" ++ css() ++ "</style>"

# The same 48 paragraphs with an inline style boundary in each.
def mixed(n: Nat) -> String:
  match n:
    case 0n: ""
    case 1n++m:
      "<p class='copy'>A page with <strong>text and a second line</strong> of words to measure the cost of reading, wrapping and scrolling. N" ++ Nat.show(m) ++ "</p>" ++ mixed(m)

# The same 30 rows must scroll by a full 1,024 px in either layout.
def timetable(n: Nat) -> String:
  match n:
    case 0n: ""
    case 1n++m:
      "<tr><td>08:15</td><td><a href='/trip'>Campo Grande para Bonito</a></td><td>Plataforma "
        ++ Nat.show(m) ++ "</td></tr>" ++ timetable(m)

# One cell per row, in the original reading order. With zero spacing
# this yields the stacked geometry even in a table-aware renderer.
def single(n: Nat) -> String:
  match n:
    case 0n: ""
    case 1n++m:
      "<tr><td>08:15</td></tr><tr><td><a href='/trip'>Campo Grande para Bonito</a></td></tr>"
        ++ "<tr><td>Plataforma " ++ Nat.show(m) ++ "</td></tr>" ++ single(m)

def fixture(source: String) -> String:
  match source:
    case "table":
      "<style>body{margin:0}table{width:100%}td{padding:18px 10px;line-height:21px}</style><body><table>"
        ++ timetable(30n) ++ "</table></body>"
    case "single":
      "<style>body{margin:0}table{width:100%;border-spacing:0}td{padding:18px 10px;line-height:21px}</style><body><table>"
        ++ single(30n) ++ "</table></body>"
    case "spaced":
      "<style>body{margin:0}table{width:100%}td{padding:74px 10px;line-height:21px}</style><body><table>"
        ++ timetable(30n) ++ "</table></body>"
    case "tight":
      "<style>body{margin:0}table{width:100%}td{padding:0px 10px;line-height:20px}</style><body><table>"
        ++ timetable(30n) ++ "</table></body>"
    case "inline":
      "<!doctype html><head>" ++ sheet() ++ "</head><body><h1>One day by the sea</h1><a href='/two'>Next page</a>" ++ mixed(48n) ++ "</body>"
    case css: markup(css,"N")

# Resolve a fixture in memory. No network latency enters a scroll sample.
def resolved(linked: Bool, html: String) -> String:
  match linked:
    case True{}:
      page = H.parse(U.Abs{"https","site.test",443,"/one"},html)
      H.render(page,[X.Sheet{"https://site.test/theme.css",Rules.unsorted(css())}])
    case False{}: H.read(U.Abs{"https","site.test",443,"/one"},html)

def reply(html: String, linked: Bool) -> C.Reply:
  data = resolved(linked,html)
  C.decode(String.lines("OK\thttps://site.test/one\n" ++ data))

def page(s: B.State) -> B.Page:
  B.State{p,m,c} = s
  p

def draw(s: B.State, fs: F.Fonts, old: List<&2,R.Run>) -> V.Frame:
  V.draw(s,fs,2,1600,1120,True{},old)

def check(f: V.Frame) -> IO(List<&2,R.Run>):
  V.Frame{img,+runs} = f
  do IO<List<&2,R.Run>>:
    stamp : U32 <- IO.pure(U32,Pixel.pixel(11n,img,132,280))
    Q.assert(Bool.not(List.is_empty(&2,R.Run,runs)),"no visible lines")
    return runs

def scroll(n: Nat, +s: B.State, +fs: F.Fonts, +cfg: B.Config, old: List<&2,R.Run>, prev: Nat) -> IO(B.State):
  match n:
    case 0n: IO.pure(B.State,s)
    case 1n+m:
      do IO<B.State>:
        +next : B.State <- B.control(page(s),Scroll{240.0,300.0,0.0,(0.0 - 128.0 : F32)},cfg,False{})
        runs : List<&2,R.Run> <- check(draw(next,fs,old))
        +now : Nat <- IO.now()
        IO.print("scroll " ++ U32.show(M.elapsed(now,prev)))
        scroll(m,next,fs,cfg,runs,now)

def run(+source: String, +cfg: B.Config, +fs: F.Fonts) -> IO(Unit):
  +one = History.visit(History.start(),D.Web{"https://site.test/one"})
  +second = C.decode(String.lines("OK\thttps://site.test/two\nT\tSecond page"))
  +s = B.initial(cfg)
  do IO<Unit>:
    +t : Nat <- IO.now()
    html : String = fixture(source)
    +first : B.State = B.land(reply(html,String.starts_with(source,"<link")),page(s),one,cfg,False{})
    Q.assert(String.eq(B.current(page(first)),"https://site.test/one"),"load")
    +parsed : Nat <- IO.now()
    runs : List<&2,R.Run> <- check(draw(first,fs,[]))
    +painted : Nat <- IO.now()
    +end : B.State <- scroll(16n,first,fs,cfg,runs,painted)
    +next : B.State = B.land(second,page(end),History.visit(B.history(page(end)),D.Web{"https://site.test/two"}),cfg,False{})
    discard : List<&2,R.Run> <- check(draw(next,fs,[]))
    +before : Nat <- IO.now()
    +back : B.State <- B.control(page(next),Key{63234,True{}},cfg,False{})
    done : List<&2,R.Run> <- check(draw(back,fs,[]))
    last : Nat <- IO.now()
    Q.assert(F32.is_eq(History.scroll(B.history(page(back))),1024.0),"restore position")
    IO.print("load " ++ U32.show(M.elapsed(parsed,t)) ++ " paint " ++ U32.show(M.elapsed(painted,parsed)) ++ " back " ++ U32.show(M.elapsed(last,before)))

def choose(xs: List<String>) -> String:
  match xs:
    case _ <> "table" <> Nil{}: "table"
    case _ <> "plain" <> Nil{}: ""
    case _ <> "inline" <> Nil{}: "inline"
    # Same text and widths as styled, with all 50 items in one flex column.
    case _ <> "column" <> Nil{}: "<style>" ++ css() ++ "body{display:flex;flex-direction:column}</style>"
    case _ <> "linked" <> Nil{}: "<link rel='stylesheet' href='theme.css'>"
    case _: sheet()

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    +fonts : F.Fonts <- F.prepared("build/reader/")
    run(choose(args),B.Config{"",fonts,800,508,2},fonts)
