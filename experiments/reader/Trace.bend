# One loop, in points, finishing at the start. Small scrolls, direction
# changes, page jumps, the bottom edge and a return to the first line.
import Base

def path() -> List<&2, U32>:
  [1, 4, 12, 23, 39, 60, 86, 117, 148, 179, 201, 217, 224, 218, 201, 174,
   151, 137, 136, 537, 562, 590, 632, 687, 740, 791, 835, 912, 963, 964, 450, 0]

def repeat(n: Nat) -> List<&2, U32>:
  match n:
    case 0n:
      []
    case 1n+m:
      List.append(&2, U32, path(), repeat(m))
