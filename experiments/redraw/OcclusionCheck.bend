import Base
import ./Occlusion.bend as O
import ./VisibilityReview.bend as V
import ./Check.bend as C

def hit(event: V.Hit) -> IO(Unit):
  match event:
    case V.Hit{frame, start, got, prev, old, next}:
      C.assert(U32.is_eq(frame, 2) && U32.is_eq(start, 400) && U32.is_eq(got, 900)
        && U32.is_eq(prev, 300) && U32.is_eq(old, 1) && U32.is_eq(next, 2),
        "acquisition and surfaces across cover")
    case V.Missing{}:
      IO.die(Unit, 1, "Missing transition")

def check_phase(p: V.Phase) -> IO(Unit):
  V.Phase{nv, tv, nc, tc} = p
  C.assert(U32.is_eq(nv, 1) && U32.is_eq(tv, 250) && U32.is_eq(nc, 1)
    && U32.is_eq(tc, 125) && String.eq(V.average(0, 0), "-"), "settled views")

def settled() -> IO(Unit):
  events : List<&2, V.Row> = [
    V.row("view 1 0 0"),
    V.row("frame 1 80000 80100 80300 80200 80250 1 1 0"),
    V.row("view 90000 1 1"),
    V.row("frame 2 140000 140250 140600 140400 140500 2 1 1"),
    V.row("view 150000 0 1"),
    V.row("frame 3 149000 151000 151600 151200 151300 1 1 2"),
    V.row("frame 4 200000 200125 200600 200200 200500 2 1 3")]
  check_phase(V.phase(events, False{}, 0, 0, V.Phase{0,0,0,0}))

def main() -> IO(Unit):
  # A callback for frame 1 arrives after the record for frame 2.
  +events : List<&2, V.Row> = [
    V.row("frame 1 90 100 340 200 300 1 1 0"),
    V.row("view 420 0 1"),
    V.row("frame 2 400 900 1020 940 1000 2 1 1"),
    V.row("shown 2 1030 1025"),
    V.row("shown 1 1040 0")]
  do IO<Unit>:
    C.assert(U32.is_eq(O.width(449, True{}), 690) && U32.is_eq(O.width(450, True{}), 860)
      && U32.is_eq(O.width(1800, True{}), 690) && U32.is_eq(O.width(500, False{}), 690),
      "cover and edge schedules")
    hit(V.edge(events, 420, 0, 0))
    settled()
    C.assert(String.eq(V.callback(events, 1), "1040 0") && String.eq(V.callback(events, 2), "1030 1025")
      && String.eq(V.callback(events, 3), "- -"), "missing vs skipped callbacks")
    IO.print("PASS coverage, settled views, previous GPU completion and out-of-order callbacks")
