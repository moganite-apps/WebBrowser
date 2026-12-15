# Replay 8 processes per display/worker setting. Keep both orders and tails.
import Base
import ../redraw/Timing.bend as M
import ../redraw/Review.bend as R
import ../redraw/Check.bend as C
import ./Input.bend as I

type Group is Data:
  Group{rows: List<&2, M.Sample>, starts: List<&2, U32>, cpu: F32, rss: U32}

def empty() -> Group:
  Group{[], [], 0.0, 0}

def seconds(s: String) -> F32:
  Maybe.default(&2, F32, F32.read(s), 1000000.0)

def add(g: Group, rows: List<&2, M.Sample>, start: U32, cpu: F32, rss: U32) -> Group:
  Group{old, ts, total, peak} = g
  Group{List.append(&2, M.Sample, old, rows), start <> ts, (total + cpu : F32), U32.max(peak, rss)}

def accept(fields: List<&2, String>, time: List<&2, String>, mem: List<&2, String>,
  +conf: String, warm: U32, +rows: List<&2, M.Sample>, g: Group) -> IO(Group):
  match fields time mem:
    case "run" <> mode <> scale <> threads <> t <> first <> total <> Nil{}
      real <> "real" <> user <> "user" <> sys <> "sys" <> Nil{}
      bytes <> "maximum" <> "resident" <> "set" <> "size" <> Nil{}:
      +start = R.number(t)
      +cpu = (seconds(user) + seconds(sys) : F32)
      +rss = R.number(bytes)
      do IO<Group>:
        C.assert(String.eq(mode ++ " " ++ scale ++ " " ++ threads, conf), "unexpected trial order")
        C.assert(U32.is_eq(R.number(first), warm) && U32.is_eq(R.number(total), M.wall(rows)), "wall time")
        C.assert(((cpu > 0.0) && (cpu < 10000.0) : F32) && ((rss > 1000000) && (start < 999999) : U32), "process metrics")
        return add(g, rows, start, cpu, rss)
    case _ _ _:
      IO.die(Group, 1, "Invalid process record")

def count(xs: List<&2, M.Sample>) -> Bool:
  Nat.is_eq(List.length(&2, M.Sample, xs), 32n)

def show(name: String, g: Group) -> IO(Unit):
  Group{+rows, ts, cpu, rss} = g
  +sorted = List.sort(~U32, ~U32.is_le, ts)
  +a = M.quantile(sorted, 4, 50)
  +b = M.quantile(sorted, 4, 75)
  start = (U32.to_f32((a + b : U32)) / 2.0 : F32)
  slow = List.filter(~M.Sample, ~(s => U32.is_ge(M.total(s), 17)), rows)
  do IO<Unit>:
    C.assert(Nat.is_eq(List.length(&2, M.Sample, rows), 384n), "incomplete mode")
    IO.print(name ++ " frames=384 startup_median_ms=" ++ F32.show(start)
      ++ " avg_cpu_s=" ++ F32.show((cpu / 4.0 : F32))
      ++ " max_rss_mib=" ++ F32.show((U32.to_f32(rss) / 1048576.0 : F32))
      ++ " ge17=" ++ Nat.show(List.length(&2, M.Sample, slow)))
    M.summary(rows)

def read(order: List<&2, Bool>, xs: List<&2, String>, +conf: String, +plain: Group, +cache: Group) -> IO(Unit):
  match order xs:
    case Nil{} Nil{}:
      do IO<Unit>:
        show("fresh", plain)
        show("cache", cache)
    case +mode <> tail header <> draw <> present <> other <> total <> warm <> a <> b <> c <> time <> mem <> rest:
      +w = R.line(warm)
      +one = R.line(a)
      +two = R.line(b)
      +three = R.line(c)
      +rows = List.concat(&2, M.Sample, [one, two, three])
      do IO<Unit>:
        C.assert(count(w) && count(one) && count(two) && count(three), "incomplete trace")
        C.assert(String.eq(M.report(~M.drawing, "draw", rows), draw)
          && String.eq(M.report(~M.presenting, "present", rows), present)
          && String.eq(M.report(~M.other, "other", rows), other)
          && String.eq(M.report(~M.total, "total", rows), total), "incorrect saved summary")
        +new : Group <- accept(String.split(header, ' '), String.split(time, ' '), String.split(mem, ' '),
          I.name(mode) ++ " " ++ conf, M.wall(w), rows, Bool.pick(Group, mode, cache, plain))
        read(tail, rest, conf, Bool.pick(Group, mode, plain, new), Bool.pick(Group, mode, new, cache))
    case _ _:
      IO.die(Unit, 1, "Expected eight complete runs")

def group(+name: String, conf: String) -> IO(Unit):
  do IO<Unit>:
    f : File <- IO.try(File, File.open("experiments/reader/profiles/" ++ name ++ ".txt", "r"))
    pair : File & Result<&1, &1, U32 & String, String> <- File.read(f, 65536)
    text : String <- R.close(pair)
    IO.print(name)
    read([False{},True{},True{},False{},True{},False{},False{},True{}],
      String.lines(String.trim(text)), conf, empty(), empty())

def main() -> IO(Unit):
  do IO<Unit>:
    group("standard1", "1 10")
    group("standard2", "2 10")
    group("single2", "2 1")
