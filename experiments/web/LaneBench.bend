# Use one renderer build for the page controls and the pixel oracle.
import Base
import ./GridBench.bend as Bench
import ./EdgeSuite.bend as Check

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> "check" <> Nil{}: Check.main()
    case other: Bench.run(other)

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(args)
