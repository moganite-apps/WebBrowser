# Include runtime setup before the first Bend action. The parent and child
# share CLOCK_MONOTONIC on this Mac. Print only after the window has closed.
import Base
import ./Opening.bend as O
import ./Paint.bend as P
import ../redraw/Timing.bend as M
import ../redraw/Check.bend as Q

def child(begin: Maybe<&2,Nat>) -> IO(Unit):
  match begin:
    case Some{+tick}:
      do IO<Unit>:
        +now : Nat <- IO.now()
        O.launch(P.AfterOpen{},"bins")
        Q.assert(Nat.is_le(tick,now),"invalid parent clock")
        IO.print(U32.show(M.elapsed(now,tick)))
    case None{}:
      IO.die(Unit,2,"invalid parent timestamp")

def check(status: U32, out: String, +err: String, gpu: String) -> IO(Unit):
  do IO<Unit>:
    Q.assert(U32.is_zero(status) && String.eq(err,""),"child failed or missing GPU archive " ++ err)
    IO.print(gpu ++ "\n" ++ String.trim(out))

def unpack(result: U32 & (String & String), gpu: String) -> IO(Unit):
  (status,out,err) = result
  check(status,out,err,gpu)

def launch(path: String, +gpu: String) -> IO(Unit):
  do IO<Unit>:
    t : Nat <- IO.now()
    run : U32 & (String & String) <- IO.try(U32 & (String & String),
      Process.run(path,["+RTS","--gpu",gpu,"-RTS","child",Nat.show(t)],"",65536,30000))
    unpack(run,gpu)

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> "child" <> stamp <> Nil{}:
      child(Nat.read(stamp))
    case path <> "on" <> Nil{}:
      launch(path,"on")
    case path <> "512MB" <> Nil{}:
      launch(path,"512MB")
    case _:
      IO.die(Unit,2,"Usage: MetalStart +RTS --gpu off -RTS on|512MB")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
