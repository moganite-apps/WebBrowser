import Base
import ./Desktop.bend as D

def scale(one: Bool) -> IO(Unit):
  match one:
    case True{}:
      D.run(False{})
    case False{}:
      IO.die(Unit, 2, "Usage: sunset [1x]")


def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> Nil{}:
      D.run(True{})
    case _ <> flag <> Nil{}:
      scale(String.eq(flag, "1x"))
    case _:
      IO.die(Unit, 2, "Usage: sunset [1x]")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
