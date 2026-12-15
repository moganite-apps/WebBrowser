import Base
import ./Article.bend as A
import ./Flow.bend as L
import ../redraw/Check.bend as C

def valid(d: A.Document) -> Bool:
  match d:
    case A.Article{A.Block{A.Body{}, s} <> Nil{}}:
      String.eq(s, "Café na praça")
    case _:
      False{}

def invalid(d: A.Document) -> Bool:
  match d:
    case A.Invalid{}:
      True{}
    case _:
      False{}

def text(bs: List<&2, A.Block>) -> List<&2, String>:
  match bs:
    case Nil{}:
      []
    case A.Block{role, s} <> tail:
      List.append(&2, String, List.filter(~String, ~L.nonempty, String.split(s, ' ')), text(tail))

def check(xs: List<&2, L.Line>, +end: U32, +limit: F32) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case L.Line{+y, +st, +s} <> tail:
      (y >= end : U32) && (L.measure(st, s) <= limit : F32) && Bool.not(String.is_empty(s))
        && check(tail, (y + L.height(st) : U32), limit)

def line(l: L.Line, tail: List<&2, String>) -> List<&2, String>:
  L.Line{y, st, s} = l
  s <> tail

def verify(p: L.Page, +w: U32, expected: String) -> IO(U32):
  L.Page{+x, +h, +rows} = p
  pieces = List.foldr(~&2, ~L.Line, ~List<&2, String>, ~line, rows, [])
  do IO<U32>:
    C.assert(String.eq(String.join(pieces, " "), expected), "lost or reordered words")
    C.assert(check(rows, 0, U32.to_f32((w - 2 * x : U32))), "overlap, overflow or empty line")
    IO.print("width=" ++ U32.show(w) ++ " lines=" ++ Nat.show(List.length(&2, L.Line, rows)) ++ " height=" ++ U32.show(h))
    return h

def main() -> IO(Unit):
  +pre : String = "<!doctype html>\n<meta charset=\"utf-8\">\n<title>Test</title>\n<main>\n"
  +end : String = "\n</main>"
  do IO<Unit>:
    C.assert(valid(A.parse(pre ++ "<p>Café na praça</p>" ++ end)), "UTF-8")
    C.assert(invalid(A.parse(pre ++ "<p>a</h1>" ++ end)) && invalid(A.parse(pre ++ "<p><b>a</b></p>" ++ end))
      && invalid(A.parse(pre ++ "<p>a</p>")) && invalid(A.parse(pre ++ "<script>x</script>" ++ end)), "invalid markup")
    +bs : List<&2, A.Block> <- A.load()
    +fs : L.Fonts <- L.fonts()
    +expected : String <- IO.pure(String, String.join(text(bs), " "))
    a : U32 <- verify(L.page(bs, fs, 360), 360, expected)
    +b : U32 <- verify(L.page(bs, fs, 800), 800, expected)
    c : U32 <- verify(L.page(bs, fs, 960), 960, expected)
    C.assert((a > b : U32) && U32.is_eq(b, c), "reflow and max line width")
    IO.print("PASS markup, content order, width and reflow")
