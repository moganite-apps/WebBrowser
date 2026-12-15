# Read one macOS trace after the target exits. Native callback lines are
# asynchronous. Join by frame number, never by proximity in the file.
import Base
import ./Review.bend as R
import ./Check.bend as C

type Row is Data:
  Frame{id: U32, start: U32, got: U32, done: U32, gpu: U32, slot: U32, ok: Bool}
  View{at: U32, visible: U32, key: U32}
  Callback{id: U32, at: U32, display: U32}
  Surface{idle: Bool}
  Pool{id: U32, at: U32}
  Order{first: U32}
  Other{}

def match_row(frame: Bool, usage: Bool, id: String, x: String, y: String, d: String,
  g: String, h: String, s: String, ok: String, label: String) -> Row:
  match frame usage:
    case True{} _:
      +n = R.number(id)
      +a = R.number(x)
      +b = R.number(y)
      +end = R.number(d)
      +begin = R.number(g)
      +gpu = R.number(h)
      good = String.eq(ok, "1") && U32.is_eq(n, (R.number(label) + 1 : U32))
        && ((a <= b) && (b <= begin) && (begin <= gpu) && (gpu <= end) : U32)
      Frame{n, a, b, end, gpu, R.number(s), good}
    case _ True{}:
      Surface{String.eq(g, "0") && String.eq(s, "0") && String.eq(label, "0")}
    case _ _:
      Other{}

def parse(fields: List<&2, String>) -> Row:
  match fields:
    case tag <> a <> Nil{}:
      Bool.pick(Row, String.eq(tag, "order"), Order{R.number(a)}, Other{})
    case tag <> a <> b <> Nil{}:
      Bool.pick(Row, String.eq(tag, "pool"), Pool{R.number(a), R.number(b)}, Other{})
    case +tag <> +a <> +b <> +c <> Nil{}:
      Bool.pick(Row, String.eq(tag, "view"), View{R.number(a), R.number(b), R.number(c)},
        Bool.pick(Row, String.eq(tag, "shown"), Callback{R.number(a), R.number(b), R.number(c)}, Other{}))
    case +tag <> +id <> x <> +y <> d <> +g <> h <> +s <> ok <> +label <> Nil{}:
      match_row(String.eq(tag, "frame"), String.eq(tag, "usage") && String.eq(id, "start")
        && (R.number(y) > 3 : U32), id, x, y, d, g, h, s, ok, label)
    case _:
      Other{}

def row(line: String) -> Row:
  parse(String.split(line, ' '))

def callback(xs: List<&2, Row>, +id: U32) -> String:
  match xs:
    case Nil{}:
      "- -"
    case Callback{n, t, stamp} <> rest:
      Bool.pick(String, U32.is_eq(n, id), U32.show(t) ++ " " ++ U32.show(stamp), callback(rest, id))
    case _ <> rest:
      callback(rest, id)

type Hit is Data:
  Hit{frame: U32, start: U32, got: U32, prev_gpu: U32, previous: U32, current: U32}
  Missing{}

# Select the first acquisition that returned after the visibility notice.
# It may already have been in flight when AppKit delivered the notice.
def edge(xs: List<&2, Row>, +at: U32, gpu: U32, previous: U32) -> Hit:
  match xs:
    case Nil{}:
      Missing{}
    case Frame{id, a, +b, d, g, +slot, ok} <> rest:
      Bool.pick(Hit, (b >= at : U32), Hit{id, a, b, gpu, previous, slot}, edge(rest, at, g, slot))
    case _ <> rest:
      edge(rest, at, gpu, previous)

def describe(hit: Hit, all: List<&2, Row>, at: U32, key: U32) -> IO(Unit):
  match hit:
    case Missing{}:
      IO.print("covered after last acquisition")
    case Hit{+id, +a, +b, +gpu, previous, current}:
      do IO<Unit>:
        C.assert((gpu <= a : U32), "previous GPU pass unfinished")
        IO.print("cover " ++ U32.show(at) ++ " " ++ U32.show(key) ++ " " ++ U32.show(id)
          ++ " " ++ U32.show(a) ++ " " ++ U32.show(b) ++ " " ++ U32.show((b - a : U32))
          ++ " " ++ U32.show(gpu) ++ " " ++ callback(all, (id - 1 : U32))
          ++ " " ++ U32.show(previous) ++ " " ++ U32.show(current))

def transition(fall: Bool, +all: List<&2, Row>, +at: U32, key: U32) -> IO(Unit):
  match fall:
    case False{}:
      IO.pure(Unit, Unit{})
    case True{}:
      describe(edge(all, at, 0, 0), all, at, key)

type Counts is Data:
  Counts{frames: U32, peak: U32, slow: U32, callbacks: U32, skipped: U32,
    covers: U32, checked: U32, idle: U32}

def report(c: Counts) -> IO(Unit):
  Counts{+n, p, slow, +cb, +z, falls, checks, idle} = c
  do IO<Unit>:
    C.assert(((n > 0) && (cb <= n) && (z <= cb) : U32), "missing frames or extra callbacks")
    IO.print("summary " ++ U32.show(n) ++ " " ++ U32.show(p) ++ " " ++ U32.show(slow)
      ++ " " ++ U32.show(cb) ++ " " ++ U32.show(z) ++ " " ++ U32.show(falls)
      ++ " " ++ U32.show(checks) ++ " " ++ U32.show(idle))

def walk(rows: List<&2, Row>, +all: List<&2, Row>, v: U32, c: Counts) -> IO(Unit):
  match rows c:
    case Nil{} state:
      report(state)
    case Frame{id, a, b, d, g, s, ok} <> rest Counts{+n, p, late, cb, z, oc, k, idle}:
      +dt = (b - a : U32)
      do IO<Unit>:
        C.assert(ok && U32.is_eq(id, (n + 1 : U32)), "invalid frame order or GPU timing")
        walk(rest, all, v, Counts{(n + 1 : U32), U32.max(p, dt),
          (late + Bool.to_u32((dt >= 1000000 : U32)) : U32), cb, z, oc, k, idle})
    case View{t, +vis, key} <> rest Counts{n, p, late, cb, z, oc, k, idle}:
      +fall = U32.is_eq(v, 1) && U32.is_zero(vis)
      do IO<Unit>:
        transition(fall, all, t, key)
        walk(rest, all, vis, Counts{n, p, late, cb, z, (oc + Bool.to_u32(fall) : U32), k, idle})
    case Callback{id, t, stamp} <> rest Counts{n, p, late, cb, z, oc, k, idle}:
      walk(rest, all, v, Counts{n, p, late, (cb + 1 : U32),
        (z + Bool.to_u32(U32.is_zero(stamp)) : U32), oc, k, idle})
    case Surface{free} <> rest Counts{n, p, late, cb, z, oc, k, idle}:
      walk(rest, all, v, Counts{n, p, late, cb, z, oc, (k + 1 : U32),
        (idle + Bool.to_u32(free) : U32)})
    case _ <> rest state:
      walk(rest, all, v, state)

# Ignore startup and the first 50 ms after every view notification. A
# frame already in flight at the notice is excluded from both groups.
type Phase is Data:
  Phase{visible: U32, visible_us: U32, covered: U32, covered_us: U32}

def phase(xs: List<&2, Row>, +seen: Bool, +v: U32, +since: U32, p: Phase) -> Phase:
  match xs p:
    case Nil{} result:
      result
    case View{t, +vis, key} <> rest result:
      phase(rest, seen || U32.is_eq(vis, 1), vis, t, result)
    case Frame{id, +a, b, d, g, s, ok} <> rest Phase{nv, tv, nc, tc}:
      +stable = seen && (a >= since + 50000 : U32)
      +x = Bool.to_u32(stable && U32.is_eq(v, 1))
      +y = Bool.to_u32(stable && U32.is_zero(v))
      +dt = (b - a : U32)
      phase(rest, seen, v, since, Phase{(nv + x : U32), (tv + x * dt : U32),
        (nc + y : U32), (tc + y * dt : U32)})
    case _ <> rest result:
      phase(rest, seen, v, since, result)

def average(n: U32, sum: U32) -> String:
  match n:
    case 0:
      "-"
    case k:
      U32.show((sum / k : U32))

def phases(p: Phase) -> IO(Unit):
  Phase{+nv, tv, +nc, tc} = p
  IO.print("phase " ++ U32.show(nv) ++ " " ++ average(nv, tv)
    ++ " " ++ U32.show(nc) ++ " " ++ average(nc, tc))

# A worker can print a pool marker after another thread has begun work.
# Align the two sequences by ID, using the clock to decide which came first.
def marker(r: Row) -> Bool:
  match r:
    case Pool{i, t}:
      True{}
    case _:
      False{}

def frame(r: Row) -> Bool:
  match r:
    case Frame{i, a, b, d, g, s, ok}:
      True{}
    case _:
      False{}

def gaps(pools: List<&2, Row>, frames: List<&2, Row>, order: U32, +n: U32,
  overlaps: U32, shortest: U32) -> IO(Unit):
  match pools frames:
    case Pool{last, t} <> Nil{} Nil{}:
      do IO<Unit>:
        C.assert((n > 0 : U32) && U32.is_eq(last, (n + 1 : U32)), "last pool marker")
        IO.print("drain " ++ U32.show(order) ++ " " ++ U32.show(n)
          ++ " " ++ U32.show(overlaps) ++ " " ++ U32.show(shortest))
    case Pool{prev, +t} <> ps Frame{id, +a, b, d, g, s, ok} <> fs:
      do IO<Unit>:
        C.assert(U32.is_eq(prev, (n + 1 : U32)) && U32.is_eq(id, (n + 2 : U32)), "pool sequence")
        gaps(ps, fs, order, (n + 1 : U32), (overlaps + Bool.to_u32((a < t : U32)) : U32),
          U32.min(shortest, (U32.max(t, a) - t : U32)))
    case _ _:
      IO.die(Unit, 1, "Incomplete pool trace")

def pools(xs: List<&2, Row>) -> IO(Unit):
  match xs:
    case Nil{}:
      IO.pure(Unit, Unit{})
    case Order{first} <> +rest:
      gaps(List.filter(~Row, ~marker, rest), List.drop(&2, Row, List.filter(~Row, ~frame, rest), 1n),
        first, 0, 0, 4294967295)
    case _ <> rest:
      pools(rest)

def read(pair: File & Result<&1, &1, U32 & String, U32>) -> IO(String):
  (file, result) = pair
  do IO<String>:
    bytes : U32 <- IO.pass(U32, result)
    data : File & Result<&1, &1, U32 & String, String> <- File.read(file, bytes)
    R.close(data)

def audit(+path: String) -> IO(Unit):
  do IO<Unit>:
    file : File <- IO.try(File, File.open(path, "r"))
    pair : File & Result<&1, &1, U32 & String, U32> <- File.size(file)
    raw : String <- read(pair)
    +rows : List<&2, Row> <- IO.pure(List<&2, Row>, List.foldr(~&2, ~String, ~List<&2, Row>,
      ~(s => rest => row(s) <> rest), String.lines(raw), []))
    IO.print("trace " ++ path)
    walk(rows, rows, 0, Counts{0,0,0,0,0,0,0,0})
    phases(phase(rows, False{}, 0, 0, Phase{0,0,0,0}))
    pools(rows)

def files(xs: List<String>) -> IO(Unit):
  match xs:
    case Nil{}:
      IO.pure(Unit, Unit{})
    case path <> rest:
      do IO<Unit>:
        audit(path)
        files(rest)

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> name <> rest:
      files(name <> rest)
    case _:
      IO.die(Unit, 2, "Usage: visibility-review trace.log ...")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
