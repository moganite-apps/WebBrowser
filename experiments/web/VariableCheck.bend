# Compare full worker responses, including link targets and profile reuse.
import Base
import ./VariableBench.bend as Bench
import ./MediaBench.bend as M
import ./MediaCheck.bend as Prior
import ./ImageCheck.bend as I
import ./Browser.bend as B
import ./PhotoScrollCheck.bend as Photos
import ../reader/Flow.bend as F
import ../navigation/Layout.bend as L
import ./Values.bend as V
import ./Cascade.bend as C
import ./Sheets.bend as X
import ./StyledHtml.bend as H
import ../redraw/Check.bend as Q
import bend-kit-url@0.4.1.0/url.bend as U

def url() -> U.Abs:
  U.Abs{"https","site.test",443,"/"}

def rows(css: String, body: String) -> String:
  H.read(url(),"<style>" ++ css ++ "</style><body>" ++ body ++ "</body>")

def same(css: String, control: String, +body: String) -> Bool:
  +expected = rows(control,body)
  String.eq(rows(css,body),expected) && Bool.not(String.eq(rows("",body),expected))

def scopes() -> IO(Unit):
  +body : String = "<section><p>One</p></section><p>Two</p>"
  css = ":root{--Ink:#123;--title:var(--Ink);--ink:red}html{--Ink:blue}"
    ++ "section{--Ink:#456}p{background:var(--title);color:VAR( --Ink );padding:var(--pad, 3px 8px)}"
  control : String = "p{background:#123;color:#123;padding:3px 8px}section p{color:#456}"
  +inline : String = "<p style='--a:red;color:var(--a);background:var(--b)'>Local</p>"
  do IO<Unit>:
    Q.assert(same(css,control,body),"root specificity, case, alias scope and sibling isolation")
    Q.assert(same("p{--ink:red;--ink:green;color:var(--ink)}","p{color:green}",body),"last declaration")
    Q.assert(same("p{--a:blue!important;--b:#fff}","p{--a:blue!important;color:blue!important;background:#fff}",inline),"inline, important definition and reference")
    Q.assert(same("p{--a:blue!important;color:var(--a)}section p{--a:red}","p{color:blue}",body),"important and specificity")
    Q.assert(same(":root{--x:green}section{--x:initial}p{color:var(--x,red)}","p{color:green}section p{color:red}",body),"initial shadows inherited value")
    Q.assert(same(":root{--x:green}section{--x:inherit}p{color:var(--x,red)}","p{color:green}",body),"explicit inheritance")
    IO.print("PASS root, inheritance, case, aliases, shorthands, inline and priority")

def invalid() -> IO(Unit):
  +body : String = "<p>Fallback</p>"
  +cycle : String = "p{--a:var(--b,blue);--b:var(--a,green);--c:var(--a,red);color:var(--c)}"
  do IO<Unit>:
    Q.assert(same(cycle,"p{color:red}",body),"cycle fallback outside the cycle")
    Q.assert(same("p{--a:var(--a,red);color:var(--a,var(--missing,rgb(0,0,255)))}","p{color:blue}",body),"nested and comma fallback")
    Q.assert(same("body{color:green}p{color:red;color:var(--missing)}","body{color:green}p{color:green}",body),"missing masks earlier declaration")
    Q.assert(same("body{color:green}p{--n:8px;color:red;color:var(--n,blue)}","body{color:green}p{color:green}",body),"wrong type does not trigger fallback")
    Q.assert(same("p{--size:5;padding:var(--size)px;color:#123}","p{color:#123}",body),"no token splicing")
    Q.assert(same("p{--x:green;color:var(--x)!IMPORTANT;color:blue}","p{color:green}",body),"consumer importance")
    IO.print("PASS cycles, nested fallback, invalid substitutions and priority")

def external() -> IO(Unit):
  +body : String = "<body><p><a href='/map'>Atlas</a></p></body>"
  html = "<style>:root{--ink:red;--pad:8px}</style><link rel='stylesheet' href='/theme.css'>"
    ++ "<style>@media(width<480px){:root{--pad:12px}}a{padding:var(--pad)}</style>" ++ body
  +doc = H.parse(url(),html)
  css : String = ":root{--ink:blue}a{color:var(--ink)}@media print{:root{--ink:red}}"
  +actual = H.render(doc,[X.Sheet{"https://site.test/theme.css",C.unsorted(css)}])
  expected = H.read(url(),"<style>a{color:blue;padding:8px}@media(width<480px){a{padding:12px}}</style>" ++ body)
  +early = H.preview_rows(H.preview(doc,380))
  control = H.read(url(),"<style>a{padding:12px}</style>" ++ body)
  do IO<Unit>:
    Q.assert(String.eq(actual,expected) && String.starts_with(actual,"MQ\n"),"external theme across profiles")
    Q.assert(String.eq(early,control),"embedded values before fetch")
    IO.print("PASS external source order, conditional root and preview")

def colors() -> IO(Unit):
  do IO<Unit>:
    Q.assert(U32.is_eq(V.color("oklch(0.627955 0.257683 29.2339)"),16711680),"sRGB red")
    Q.assert(U32.is_eq(V.color("oklch(86.644% 0.29483 142.495deg)"),65280),"sRGB green")
    Q.assert(U32.is_eq(V.color("oklch(0.452014 0.313214 264.052)"),255),"sRGB blue")
    Q.assert(U32.is_eq(V.color("oklch(50% 0 0)"),V.color("#636363")),"neutral grey")
    Q.assert(U32.is_eq(V.color("oklch(0.45 0.01 107 / 0.5)"),V.invalid())
      && U32.is_eq(V.color("oklch(1 0 invalid)"),V.invalid()),"unsupported alpha or invalid hue")
    Q.assert(same(":root{--ink:oklch(50% 0 0)}p{color:var(--ink)}","p{color:#636363}","<p>Label</p>"),"opaque color in a variable")
    IO.print("PASS OKLCH primary colors, gray, syntax and substitution")

def unused(n: Nat) -> String:
  match n:
    case 0n: ""
    case 1n++k: "--x" ++ U32.show(U32.from_nat(k)) ++ ":10px;" ++ unused(k)

def scanner() -> IO(Unit):
  +body : String = "<p>Bounded</p>"
  +begin : String = "p{color:green}"
  +end : String = "p{color:blue}"
  +noise = String.repeat("/*}*/.x{}",127n)
  +chunk = String.repeat(" ",256n)
  +large = String.repeat(chunk,128n)
  do IO<Unit>:
    Q.assert(same(begin ++ noise ++ end,begin,body),"ignore rule 129")
    Q.assert(same(noise ++ begin ++ end,begin,body),"comments and closing brace 128")
    Q.assert(same(begin ++ large ++ end,begin,body),"source character budget")
    Q.assert(same(begin ++ "@supports (display:grid){p{color:red}}@media screen{p{color:blue}}",end,body),"inactive scope and following group")
    IO.print("PASS comments, source and block limits, scope recovery")

def limits() -> IO(Unit):
  +body : String = "<p>Limits</p>"
  +padding = unused(64n)
  +base = ":root{" ++ padding ++ "--pad:var(--space);--space:14px}"
  do IO<Unit>:
    Q.assert(same(base ++ "p{padding:var(--pad)}","p{padding:14px}",body),"late spacing alias")
    Q.assert(same(":root{" ++ unused(96n) ++ "--ink:green}p{color:var(--ink,blue)}","p{color:blue}",body),"bounded root")
    Q.assert(same("p{" ++ padding ++ "--ink:green}p{color:var(--ink,blue)}","p{color:blue}",body),"ordinary declaration limit")
    IO.print("PASS root and ordinary declaration budgets")

def pages(+fs: F.Fonts) -> IO(Unit):
  +cfg : B.Config = B.Config{"",fs,800,508,2}
  +guide = I.open(Bench.guide(True{}),cfg)
  +routes = I.open(Bench.routes(),cfg)
  do IO<Unit>:
    Q.assert(U32.is_eq(L.count(I.layout(guide)),7) && U32.is_eq(L.count(I.layout(routes)),72),"fixture links")
    M.compare_saved([800,560,481,480,380,800],guide,I.open(Bench.guide(False{}),cfg),fs)
    M.compare_saved([800,720,719,481,480,380,800],routes,I.open(M.source("responsive"),cfg),fs)
    Photos.sample(routes,fs,1600,1120,2,Photos.mixed())
    IO.print("PASS responsive tokens, destinations, offscreen hit boxes and incremental scroll")

def main() -> IO(Unit):
  do IO<Unit>:
    fs : F.Fonts <- F.prepared("build/reader/")
    scanner()
    colors()
    limits()
    scopes()
    invalid()
    external()
    pages(fs)
    Prior.main()
