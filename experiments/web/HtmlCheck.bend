import Base
import ./Address.bend as A
import ./Html.bend as H
import bend-kit-url@0.4.1.0/url.bend as U

def check(ok: Bool, why: String) -> IO(Unit):
  match ok:
    case True{}:
      IO.pure(Unit,Unit{})
    case False{}:
      IO.die(Unit,1,why)

def url(a: Maybe<&2,U.Abs>) -> String:
  match a:
    case Some{x}:
      A.show(x)
    case None{}:
      ""

def main() -> IO(Unit):
  +u : U.Abs = U.Abs{"https","site.test",443,"/dir/index?q"}
  html = "<!doctype html><head><base href='/docs/'><title>Ignored</title></head>"
    ++ "<body><h1> Guia &amp; dicas </h1><script>no()</script><style>css</style><div hidden>hidden</div>"
    ++ "<p>Olá <em>mundo</em>.</p><a href='a/../news?a=1&amp;b=2'>Mais <b>notícias</b></a>"
    ++ "<a href='//other.test/x'><img alt='Logo'></a><a href='javascript:bad()'>Inativo</a></body>"
  +out = H.read(u,html)
  do IO<Unit>:
    check(String.eq(url(A.address(" Example.com ")),"https://example.com/"),"bare host")
    check(String.eq(url(A.address("http://127.0.0.1:8000/a#f")),"http://127.0.0.1:8000/a"),"port")
    check(String.eq(url(A.resolve(u,"../two?a=1")),"https://site.test/two?a=1"),"parent")
    check(String.eq(url(A.resolve(u,"?next")),"https://site.test/dir/index?next"),"query")
    check(String.is_empty(url(A.address("file:///etc/passwd"))) && String.is_empty(url(A.address("https://x@y/")))
      && String.is_empty(url(A.resolve(u,"javascript:alert(1)"))) && String.is_empty(url(A.resolve(u,"/a\nb"))),"invalid URL")
    check(String.eq(out,"T\tGuia & dicas\nP\tOlá mundo.\nA\thttps://site.test/docs/news?a=1&b=2\tMais notícias"
      ++ "\nA\thttps://other.test/x\tLogo\nP\tInativo"),out)
    IO.print("PASS URLs, link targets, HTML entities, nested text, hidden nodes and unsupported schemes")
