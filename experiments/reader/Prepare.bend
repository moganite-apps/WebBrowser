# Build both resources and verify each decoded byte against the source face.
import Base
import ./FontPack.bend as K
import ../../../UniiBots/native/window/Font.bend as F
import ../redraw/Check.bend as C

def finish(pair: File & Result<&1, &1, U32 & String, Unit>) -> IO(Unit):
  (file, r) = pair
  do IO<Unit>:
    File.close(file)
    IO.pass(Unit, r)

def equal(a: List<&2, U32>, b: List<&2, U32>, ok: Bool) -> Bool:
  match a b:
    case Nil{} Nil{}:
      ok
    case x <> xs y <> ys:
      equal(xs, ys, ok && U32.is_eq(x, y))
    case _ _:
      False{}

def verified(got: Maybe<&2, F.Face>, expected: List<&2, U32>, id: U32) -> IO(Unit):
  match got:
    case Some{f}:
      C.assert(equal(K.encode(f,id), expected, True{}), "font resource changed metrics or contours")
    case None{}:
      IO.die(Unit, 1, "Font resource did not decode")

def absent(got: Maybe<&2, F.Face>) -> Bool:
  match got:
    case None{}:
      True{}
    case _:
      False{}

def corrupt(bytes: List<&2,U32>) -> List<&2,U32>:
  match bytes:
    case a <> b <> c <> version <> slot <> hash <> rest:
      a <> b <> c <> version <> slot <> U32.xor(hash,1) <> rest
    case _:
      []

def pack(+stem: String, +id: U32) -> IO(Unit):
  +target = "build/reader/" ++ stem ++ ".bbf"
  +source = "../UniiBots/native/window/fonts/" ++ stem ++ ".ttf"
  do IO<Unit>:
    src : F.Face <- F.Face.load(source)
    +bytes : List<&2, U32> <- IO.pure(List<&2, U32>, K.encode(src,id))
    file : File <- IO.try(File, File.open(target, "w"))
    wrote : File & Result<&1, &1, U32 & String, Unit> <- File.write_bytes(file, bytes)
    finish(wrote)
    face : Maybe<&2, F.Face> <- K.read(target,id)
    verified(face,bytes,id)
    wrong : Maybe<&2,F.Face> <- K.read(target,(id + 1 : U32))
    bad : File <- IO.try(File,File.open("build/reader/invalid.bbf","w"))
    truncated : File & Result<&1,&1,U32 & String,Unit> <- File.write_bytes(bad,List.take(&2,U32,bytes,64n))
    finish(truncated)
    short : Maybe<&2,F.Face> <- K.read("build/reader/invalid.bbf",id)
    altered : File <- IO.try(File,File.open("build/reader/invalid.bbf","w"))
    changed : File & Result<&1,&1,U32 & String,Unit> <- File.write_bytes(altered,corrupt(bytes))
    finish(changed)
    invalid : Maybe<&2,F.Face> <- K.read("build/reader/invalid.bbf",id)
    C.assert(absent(wrong) && absent(short) && absent(invalid), "bad slot, truncation or checksum accepted")
    restored : F.Face <- K.load("build/reader/invalid.bbf", source, id)
    verified(Some{restored},bytes,id)
    IO.print("PASS " ++ stem ++ " bytes=" ++ Nat.show(List.length(&2,U32,bytes)))

def main() -> IO(Unit):
  do IO<Unit>:
    pack("Inter-Regular",0)
    pack("Inter-SemiBold",1)
