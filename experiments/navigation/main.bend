import Base
import ./Desktop.bend as D
import ./Paint.bend as P

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case path <> Nil{}:
      D.run(path,P.AfterOpen{},True{},False{},4294967295n)
    case path <> "original" <> Nil{}:
      D.run(path,P.Original{},True{},False{},4294967295n)
    case path <> "bins" <> Nil{}:
      D.run(path,P.AfterOpen{},True{},False{},4294967295n)
    case path <> "reuse" <> Nil{}:
      D.run(path,P.Original{},True{},True{},4294967295n)
    case path <> "1x" <> Nil{}:
      D.run(path,P.Original{},False{},False{},4294967295n)
    case path <> "smoke" <> Nil{}:
      D.run(path,P.AfterOpen{},True{},False{},4n)
    case _:
      IO.die(Unit,2,"Usage: Caderno [original|bins|reuse|1x|smoke]")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
