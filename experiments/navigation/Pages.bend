# Only the four local routes can reach the fixture loader. The web reader
# also uses Route for link hit testing and history.
# No path supplied by a document reaches File.open.
import Base
import ../reader/Article.bend as A

type Route is Data:
  Index{}
  Dawn{}
  Market{}
  Cinema{}
  Web{url: String}

def file(route: Route) -> String:
  match route:
    case Index{}:
      "index.html"
    case Dawn{}:
      "article.html"
    case Market{}:
      "feira.html"
    case Cinema{}:
      "cinema.html"
    case Web{url}:
      ""

def resolve(s: String) -> Maybe<&2, Route>:
  match s:
    case "index.html":
      Some{Index{}}
    case "article.html":
      Some{Dawn{}}
    case "feira.html":
      Some{Market{}}
    case "cinema.html":
      Some{Cinema{}}
    case _:
      None{}

def same(a: Route, b: Route) -> Bool:
  match a b:
    case Web{x} Web{y}:
      String.eq(x,y)
    case x y:
      String.eq(file(x),file(y))

type Item is Data:
  TextBlock{block: A.Block}
  Anchor{target: Route, text: String}

type Document is Data:
  Page{items: List<&2, Item>}
  Invalid{}

def link(route: Maybe<&2, Route>, +label: String) -> Maybe<&2, Item>:
  match route:
    case Some{r}:
      ok = Bool.not(String.is_empty(String.trim(label)) || String.contains(label, "<") || String.contains(label, "&"))
      Bool.pick(Maybe<&2, Item>, ok, Some{Anchor{r, label}}, None{})
    case None{}:
      None{}

def anchor(parts: List<&2, String>, text: List<&2, String>) -> Maybe<&2, Item>:
  match parts text:
    case "<a href=" <> name <> "" <> Nil{} label <> "/a" <> Nil{}:
      link(resolve(name), label)
    case _ _:
      None{}

def plain(block: Maybe<&2, A.Block>) -> Maybe<&2, Item>:
  match block:
    case Some{b}:
      Some{TextBlock{b}}
    case None{}:
      None{}

def parse_line(fields: List<&2, String>) -> Maybe<&2, Item>:
  match fields:
    case "<p" <> start <> text <> "</p" <> "" <> Nil{}:
      anchor(String.split(start, '"'), String.split(text, '<'))
    case rest:
      plain(A.block(rest))

def prepend(item: Maybe<&2, Item>, page: Document) -> Document:
  match item page:
    case Some{h} Page{tail}:
      Page{h <> tail}
    case _ _:
      Invalid{}

def body(lines: List<&2, String>) -> Document:
  match lines:
    case "</main>" <> Nil{}:
      Page{[]}
    case row <> rest:
      prepend(parse_line(String.split(String.trim(row), '>')), body(rest))
    case Nil{}:
      Invalid{}

def header(lines: List<&2, String>) -> Document:
  match lines:
    case a <> b <> +title <> d <> h <> t <> rest:
      ok = String.eq(a,"<!doctype html>") && String.eq(b,"<meta charset=\"utf-8\">") && String.eq(d,"<main>")
      Bool.pick(Document, ok && String.starts_with(title, "<title>") && String.ends_with(title, "</title>"),
        body(h <> t <> rest), Invalid{})
    case _:
      Invalid{}

def parse(raw: String) -> Document:
  header(String.lines(String.trim(raw)))

def require(page: Document) -> IO(List<&2, Item>):
  match page:
    case Page{rows}:
      IO.pure(List<&2, Item>, rows)
    case Invalid{}:
      IO.die(List<&2, Item>, 1, "Unsupported local document or link")

def path(+dir: String, +route: Route) -> String:
  local = Bool.pick(String, same(route,Dawn{}), "experiments/reader/", "experiments/navigation/")
  Bool.pick(String,String.is_empty(dir),local,dir) ++ file(route)

def close(pair: File & Result<&1,&1,U32 & String,String>) -> IO(List<&2, Item>):
  (handle,r) = pair
  do IO<List<&2, Item>>:
    File.close(handle)
    raw : String <- IO.pass(String,r)
    require(parse(raw))

def local(dir: String, route: Route) -> IO(List<&2, Item>):
  do IO<List<&2, Item>>:
    handle : File <- IO.try(File,File.open(path(dir,route),"r"))
    pair : File & Result<&1,&1,U32 & String,String> <- File.read(handle,65536)
    close(pair)

def load(dir: String, route: Route) -> IO(List<&2, Item>):
  match route:
    case Web{url}:
      IO.die(List<&2,Item>,1,"Web addresses are never local files")
    case fixture:
      local(dir,fixture)
