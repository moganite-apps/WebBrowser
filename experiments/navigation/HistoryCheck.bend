import Base
import ./Pages.bend as D
import ./History.bend as H
import ../redraw/Check.bend as C

def valid(item: Maybe<&2, D.Item>) -> Bool:
  match item:
    case Some{D.Anchor{D.Market{}, label}}:
      String.eq(label,"Feira")
    case _:
      False{}

def blocked(item: Maybe<&2, D.Item>) -> Bool:
  match item:
    case None{}:
      True{}
    case _:
      False{}

def rejects(xs: List<&2, String>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case s <> rest:
      line = "<p><a href=\"" ++ s ++ "\">Feira</a></p>"
      blocked(D.parse_line(String.split(line,'>'))) && rejects(rest)

def fill(n: Nat, h: H.History) -> H.History:
  match n:
    case 0n:
      h
    case 1n+m:
      fill(m,H.visit(h,D.Market{}))

def size(h: H.History) -> Nat:
  H.History{past,e,future} = h
  List.length(&2,H.Entry,past)

def main() -> IO(Unit):
  +start = H.remember(H.start(),71.5,2)
  +one = H.remember(H.visit(start,D.Market{}),301.5,1)
  +two = H.visit(one,D.Cinema{})
  +prior = H.back(two)
  +again = H.forward(prior)
  +fork = H.visit(prior,D.Dawn{})
  do IO<Unit>:
    C.assert(valid(D.parse_line(String.split("<p><a href=\"feira.html\">Feira</a></p>",'>'))), "anchor")
    C.assert(rejects(["", "../reader/article.html", "/index.html", "https://example.org/", "file:///tmp/a",
      "javascript:void(0)", "index.html#id", "x\" onclick=\"y", "missing.html"]), "unsupported destination")
    C.assert(blocked(D.parse_line(String.split("<p><a href=\"feira.html\"></a></p>",'>'))), "empty label")
    C.assert(D.same(H.route(prior),D.Market{}) && F32.is_eq(H.scroll(prior),301.5)
      && U32.is_eq(H.focus(prior),1) && H.following(prior), "back restores entry")
    C.assert(D.same(H.route(again),D.Cinema{}) && Bool.not(H.following(again)), "forward")
    C.assert(D.same(H.route(H.forward(fork)),D.Dawn{}) && Bool.not(H.following(fork)), "discard forward branch")
    C.assert(F32.is_eq(H.scroll(H.back(H.back(fork))),71.5) && Bool.not(H.previous(H.back(start))), "start boundary")
    C.assert(Nat.is_eq(size(fill(120n,start)),64n), "history bound")
    index : List<&2,D.Item> <- D.load("",D.Index{})
    dawn : List<&2,D.Item> <- D.load("",D.Dawn{})
    market : List<&2,D.Item> <- D.load("",D.Market{})
    cinema : List<&2,D.Item> <- D.load("",D.Cinema{})
    IO.print("PASS four documents, local links, rejection, back, forward, branch, scroll, focus and history limit")
