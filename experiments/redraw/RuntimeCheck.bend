# Replay the recorded Metal probes offline. Durations are truncated to
# microseconds separately. Six adjacent spans can lose at most 5 us.
import Base
import ./Check.bend as C
import ./Review.bend as R

def valid(fields: List<&2, String>, index: U32) -> Bool:
  match fields:
    case tag <> id <> nil <> total <> a <> b <> c <> d <> e <> f <> Nil{}:
      +sum = (R.number(a) + R.number(b) + R.number(c) + R.number(d) + R.number(e) + R.number(f) : U32)
      +us = R.number(total)
      String.eq(tag, "probe") && U32.is_eq(R.number(id), index) && String.eq(nil, "0")
        && ((us >= sum) && (us <= sum + 5) : U32)
    case _:
      False{}

def wait_us(fields: List<&2, String>) -> U32:
  R.number(Maybe.default(&2, String, List.get(&2, String, fields, 5n), ""))

def inspect(xs: List<&2, String>, +index: U32, +block: U32, n: U32, long: U32) -> IO(Unit):
  match xs:
    case Nil{}:
      C.assert(U32.is_zero(n) && U32.is_zero(long) && U32.is_eq(index, 1), "counts")
    case +line <> rest:
      +fields = String.split(line, ' ')
      +slow = Bool.to_u32(U32.is_ge(wait_us(fields), 1000000))
      do IO<Unit>:
        C.assert(valid(fields, index), "invalid spans, sequence or nil drawable in " ++ line)
        inspect(rest, (index % block + 1 : U32), block, (n - 1 : U32), (long - slow : U32))

def count(xs: List<&2, String>) -> U32:
  U32.from_nat(List.length(&2, String, xs))

# Both one-second acquisitions in the six-run comparison straddle a
# visible-to-covered transition. Count the warm-up in the native trace.
def cover(lines: List<&2, String>, +flag: String, +on: U32, +off: U32) -> IO(Unit):
  match lines:
    case Nil{}:
      C.assert(U32.is_eq(on, 1) && U32.is_eq(off, 1), "one long acquisition per setting")
    case +header <> +rest:
      +fields = String.split(header, ' ')
      +prefix : String = "config max=2 sync=1 timeout="
      config = String.starts_with(header, prefix)
      +value = Bool.pick(String, config, String.drop(header, String.length(prefix)), flag)
      +slow = String.starts_with(header, "probe ") && U32.is_ge(wait_us(fields), 1000000)
      id = Maybe.default(&2, String, List.get(&2, String, fields, 1n), "")
      state = Maybe.default(&2, String, List.head(&2, String, rest), "")
      do IO<Unit>:
        C.assert(Bool.not(slow) || String.starts_with(state, "state " ++ id ++ " 1 0 "), "occlusion")
        cover(rest, value, (on + Bool.to_u32(slow && String.eq(value, "1")) : U32),
          (off + Bool.to_u32(slow && String.eq(value, "0")) : U32))

def transitions(enabled: Bool, lines: List<&2, String>) -> IO(Unit):
  match enabled:
    case True{}:
      cover(lines, "", 0, 0)
    case False{}:
      IO.pure(Unit, Unit{})

def audit(+key: String, size: U32, +n: U32, +long: U32, +on: U32, +off: U32) -> IO(Unit):
  path = "experiments/redraw/profiles/runtime-" ++ key ++ ".txt"
  do IO<Unit>:
    file : File <- IO.try(File, File.open(path, "r"))
    pair : File & Result<&1, &1, U32 & String, String> <- File.read(file, 131072)
    raw : String <- R.close(pair)
    +lines : List<&2, String> <- IO.pure(List<&2, String>, String.lines(raw))
    rows : List<&2, String> <- IO.pure(List<&2, String>,
      List.filter(~String, ~(s => String.starts_with(s, "probe ")), lines))
    +checks : List<&2, String> <- IO.pure(List<&2, String>,
      List.filter(~String, ~(s => String.starts_with(s, "check ")), lines))
    inspect(rows, 1, size, n, long)
    transitions(String.eq(key, "cover"), lines)
    C.assert(U32.is_eq(count(checks), (on + off : U32))
      && U32.is_eq(count(List.filter(~String, ~(s => String.ends_with(s, " 1 1 1")), checks)), on)
      && U32.is_eq(count(List.filter(~String, ~(s => String.ends_with(s, " 0 0 1")), checks)), off),
      "timeout changed or command buffer incomplete")
    IO.print("PASS " ++ key ++ " calls=" ++ U32.show(n) ++ " nil=0 waits_ge_1s=" ++ U32.show(long))

def main() -> IO(Unit):
  do IO<Unit>:
    audit("natural", 144, 576, 1, 0, 0)
    audit("cover", 144, 864, 2, 0, 0)
    audit("check", 144, 576, 0, 144, 432)
    audit("steady", 864, 864, 0, 0, 864)
