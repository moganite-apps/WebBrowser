# Identical input for correctness checks and timing. Start at the final
# position so every repetition has the same transitions, including its first.
import Base
import ./Scene.bend as S

def base(+u: U32, p: U32) -> S.View:
  S.view((800 * u : U32), (500 * u : U32), u, p)

def first(u: U32) -> S.View:
  base(u, 606)

def path() -> List<&2, U32>:
  [612, 619, 633, 647, 678, 699, 740, 813, 926, 999, 1000, 0,
   1, 101, 248, 312, 322, 323, 347, 388, 481, 500, 549, 606]
