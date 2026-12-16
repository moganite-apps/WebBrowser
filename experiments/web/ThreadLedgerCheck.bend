# A worker stays runnable across a movement whose two timestamps agree.
# Start after 2^32 ns and cut the stream in the middle of a timestamp.
import Base
import ./ThreadLedger.bend as L

def valid(rows: List<&2,L.Entry>) -> Bool:
  match rows:
    case L.Entry{1,1,2000,L.Cost{400,1600,0,0,0,1600}} <>
      L.Entry{1,2,0,L.Cost{0,0,0,0,0,0}} <>
      L.Entry{1,3,3000,L.Cost{0,400,1700,900,0,1700}} <>
      L.Entry{2,1,2000,L.Cost{0,0,0,0,2000,0}} <>
      L.Entry{2,2,0,L.Cost{0,0,0,0,0,0}} <>
      L.Entry{2,3,3000,L.Cost{2000,0,0,0,1000,0}} <> Nil{}: True{}
    case _: False{}

def verify(cursor: L.Cursor) -> Bool:
  match cursor:
    case L.Cursor{log,L.Thread{},0,0}:
      +rows = L.entries(log)
      valid(List.reverse(&2,L.Entry,rows)) && L.complete(rows)
        && Bool.not(L.complete([L.Entry{1,1,1000,L.zero()}]))
    case _: False{}

def check(edges: L.Edges) -> Bool:
  match edges:
    case L.Edges{times}:
      +plan : L.Plan = L.Plan{9000000,times,L.Codes{7,22,23,24,25}}
      first : L.Cursor = L.Cursor{L.Log{0,0,[],9000000,L.zero(),[]},L.Thread{},0,0}
      mid = L.scan("1 8999000000 7 1400500\n1 9000400500 22 2000000\n1 900240",first,plan)
      end : String = "0500 23 1700000\n1 9004100500 24 2000000\n2 8999999999 25 3000001\n2 9003000000 7 4000000\n"
      verify(L.scan(end,mid,plan))
    case _: False{}

def main() -> IO(Unit):
  a = check(L.stops(["step 2","step 0","step 3"],9000000))
  b = check(L.stops(["phase 7 0 1 0 0 1 0 0 1 0 0","phase 14 0 1 0 0 0 0 0 0 0 0","phase 21 0 1 0 0 1 0 0 1 0 1"],9000000))
  Bool.pick(IO(Unit),a && b,IO.print("PASS thread timing, clipping, zero steps, coverage and chunk boundaries"),
    IO.die(Unit,1,"incorrect per-thread times"))
