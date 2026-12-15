import Base
import ./Desktop.bend as D

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case path <> Nil{}:
      D.run(path, True{}, 4294967295n)
    case path <> "1x" <> Nil{}:
      D.run(path, False{}, 4294967295n)
    case path <> "smoke" <> Nil{}:
      D.run(path, True{}, 4n)
    case _:
      IO.die(Unit, 2, "Usage: Reader [1x|smoke]")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
