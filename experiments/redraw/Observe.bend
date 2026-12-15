# A long fixed-image control for a separate OS stack sample at 2x.
# Keep these runs out of the benchmark results.
import Base
import ./Profile.bend as P

def main() -> IO(Unit):
  P.run(2, [P.Reuse{}, P.Reuse{}, P.Reuse{}, P.Reuse{}, P.Reuse{}, P.Reuse{}], P.reports)
