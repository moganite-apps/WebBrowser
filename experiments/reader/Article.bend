# Trusted local fixture. One text-only block per line. Reject unfamiliar markup.
import Base

type Role is Data:
  Label{}
  Title{}
  Heading{}
  Body{}
  Quote{}

type Block is Data:
  Block{kind: Role, text: String}

type Document is Data:
  Article{blocks: List<&2, Block>}
  Invalid{}

def kind(+name: String) -> Maybe<&2, Role>:
  match name:
    case "<small":
      Some{Label{}}
    case "<h1":
      Some{Title{}}
    case "<h2":
      Some{Heading{}}
    case "<p":
      Some{Body{}}
    case "<blockquote":
      Some{Quote{}}
    case _:
      None{}

def content(tag: Maybe<&2, Role>, pieces: List<&2, String>, close: String) -> Maybe<&2, Block>:
  match tag pieces:
    case Some{k} +s <> end <> Nil{}:
      Bool.pick(Maybe<&2, Block>, String.eq(close, end) && Bool.not(String.contains(s, "&"))
        && Bool.not(String.is_empty(String.trim(s))), Some{Block{k, s}}, None{})
    case _ _:
      None{}

def block(fields: List<&2, String>) -> Maybe<&2, Block>:
  match fields:
    case +start <> text <> SNil{} <> Nil{}:
      content(kind(start), String.split(text, '<'), "/" ++ String.drop(start, 1n))
    case _:
      None{}

def prepend(tag: Maybe<&2, Block>, rest: Document) -> Document:
  match tag rest:
    case Some{b} Article{bs}:
      Article{b <> bs}
    case _ _:
      Invalid{}

def lines(rows: List<&2, String>) -> Document:
  match rows:
    case Nil{}:
      Invalid{}
    case s <> Nil{}:
      Bool.pick(Document, String.eq(s, "</main>"), Article{[]}, Invalid{})
    case s <> h <> t:
      prepend(block(String.split(s, '>')), lines(h <> t))

def header(xs: List<&2, String>) -> Document:
  match xs:
    case a <> b <> +c <> d <> e <> f <> rest:
      Bool.pick(Document, String.eq(a, "<!doctype html>") && String.eq(b, "<meta charset=\"utf-8\">")
        && String.starts_with(c, "<title>") && String.ends_with(c, "</title>") && String.eq(d, "<main>"),
        lines(e <> f <> rest), Invalid{})
    case _:
      Invalid{}

def parse(raw: String) -> Document:
  header(String.lines(String.trim(raw)))

def require(doc: Document) -> IO(List<&2, Block>):
  match doc:
    case Article{bs}:
      IO.pure(List<&2, Block>, bs)
    case Invalid{}:
      IO.die(List<&2, Block>, 1, "Unsupported article fixture")

def close(pair: File & Result<&1, &1, U32 & String, String>) -> IO(List<&2, Block>):
  (file, r) = pair
  do IO<List<&2, Block>>:
    File.close(file)
    text : String <- IO.pass(String, r)
    require(parse(text))

def read(path: String) -> IO(List<&2, Block>):
  do IO<List<&2, Block>>:
    file : File <- IO.try(File, File.open(path, "r"))
    pair : File & Result<&1, &1, U32 & String, String> <- File.read(file, 65536)
    close(pair)

def load() -> IO(List<&2, Block>):
  read("experiments/reader/article.html")
