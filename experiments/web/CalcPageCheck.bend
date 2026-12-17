# Compare whole CSS results, then the pixels and links users interact with.
import Base
import ./CalcCheck.bend as Math
import ./VariableCheck.bend as Prior
import ./MediaBench.bend as M
import ./ImageCheck.bend as I
import ./Browser.bend as B
import ./Cascade.bend as C
import ./Sheets.bend as X
import ./StyledHtml.bend as H
import ../reader/Flow.bend as F
import ../redraw/Check.bend as Q

def rules() -> IO(Unit):
  +body : String = "<section><p>Inside</p></section><p>Outside</p>"
  +title : String = "<h1>One</h1><h2>Two</h2>"
  do IO<Unit>:
    Q.assert(Prior.same(":root{--Base:16px;--scale:1.8}h1{font-size:calc(var(--Base)*var(--scale))}"
      ++ "h2{font-size:calc(var(--Base)*1.2)}","h1{font-size:28.8px}h2{font-size:19.2px}",title),"heading sizes")
    Q.assert(Prior.same(":root{--pad:2px;--Pad:5px}section{--pad:4px}p{padding:calc(var(--Pad) + var(--pad))}",
      "p{padding:7px}section p{padding:9px}",body),"case and scope")
    Q.assert(Prior.same("p{line-height:calc(3 / 2);max-width:calc(700px - 2 * 40px);margin:calc(1em / 2)}",
      "p{line-height:1.5;max-width:620px;margin:0.5em}",body),"scalar, length and shorthand")
    Q.assert(Prior.same("p{padding:3px;padding:calc(4px + 3em);width:calc((4px + 6px) * 5)}",
      "p{padding:3px;width:50px}",body),"invalid literal keeps preceding value")
    Q.assert(Prior.same("p{--bad:red;padding:3px;padding:calc(var(--bad) * 2);color:blue}",
      "p{color:blue}",body),"invalid substituted value masks preceding declaration")
    Q.assert(Prior.same("p{--a:var(--a);padding:calc(var(--a, 6px)*2)!important;padding:5px}",
      "p{padding:12px}",body),"cycle fallback and importance")
    Q.assert(Prior.same("p{--n:calc(2px + 6px);padding:var(--n)}","p{padding:8px}",body),"literal formula from a variable")
    IO.print("PASS calc cascade, dimensions, shorthand, importance and computed invalidation")

def sheet() -> IO(Unit):
  +body : String = "<body><h1><a href='/map'>Atlas</a></h1></body>"
  +doc = H.parse(Prior.url(),"<style>:root{--base:16px}h1{font-size:calc(var(--base)*1.8)}</style>"
    ++ "<link rel='stylesheet' href='/sizes.css'>" ++ body)
  css : String = "@media(width<=1000px){h1{font-size:calc(var(--base)*1.4)}}"
  actual = H.render(doc,[X.Sheet{"https://site.test/sizes.css",C.unsorted(css)}])
  +expected = H.read(Prior.url(),"<style>h1{font-size:28.8px}@media(width<=1000px){h1{font-size:22.4px}}</style>" ++ body)
  early = H.preview_rows(H.preview(doc,380))
  +control = H.read(Prior.url(),"<style>h1{font-size:28.8px}</style>" ++ body)
  do IO<Unit>:
    Q.assert(String.eq(actual,expected) && Bool.not(String.eq(expected,control)),"linked media rule")
    Q.assert(String.eq(early,control),"embedded preview")
    IO.print("PASS external formulas and embedded preview")

def guide(math: Bool) -> String:
  css = Bool.pick(String,math,
    ":root{--size:16px;--space:4px}h1{font-size:calc(var(--size)*1.8)}h2{font-size:calc(var(--size)*1.5)}"
    ++ "a{padding:calc(2 * var(--space))}@media(width<=1000px){h1{font-size:calc(var(--size)*1.4)}h2{font-size:calc(var(--size)*1.2)}}",
    "h1{font-size:28.8px}h2{font-size:24px}a{padding:8px}@media(width<=1000px){h1{font-size:22.4px}h2{font-size:19.2px}}")
  "<style>" ++ css ++ "</style><body><h1>Guides</h1><h2>Field notes</h2><p><a href='/one'>First entry</a></p>"
    ++ "<p><a href='/two'>Notes on a long afternoon by the river</a></p></body>"

def main() -> IO(Unit):
  do IO<Unit>:
    Math.main()
    rules()
    sheet()
    +fs : F.Fonts <- F.prepared("build/reader/")
    +cfg : B.Config = B.Config{"",fs,800,508,2}
    M.compare_saved([800,380,1000,1001,560,800],I.open(guide(True{}),cfg),I.open(guide(False{}),cfg),fs)
    Prior.main()
