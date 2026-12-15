# Build-time asset for the reader's two bundled Inter faces only.
# Store all supported glyphs and their exact 32-bit metrics and contours.
# The lookup table and each curve list are stored in reverse order to
# allow a single forward decode with constant stack space.
import Base
import ../../../UniiBots/native/window/Font.bend as F

def word(+bits: U32, tail: List<&2, U32>) -> List<&2, U32>:
  (bits >> 24n : U32) <> ((bits >> 16n) .&. 255 : U32)
    <> ((bits >> 8n) .&. 255 : U32) <> (bits .&. 255 : U32) <> tail

def num(x: F32, tail: List<&2, U32>) -> List<&2, U32>:
  word(F32.bits(x), tail)

def curves(q: F.Quads, out: List<&2, U32>) -> List<&2, U32>:
  match q:
    case F.QNil{}:
      out
    case F.QCon{a,b,c,d,e,f,rest}:
      curves(rest, 1 <> num(a,num(b,num(c,num(d,num(e,num(f,out)))))))

def glyphs(gs: List<&2, F.Glyph>, out: List<&2, U32>) -> List<&2, U32>:
  match gs:
    case Nil{}:
      out
    case F.Glyph{adv, q} <> rest:
      glyphs(rest, curves(q, 0 <> num(adv,out)))

def checksum(bytes: List<&2, U32>, n: U32) -> U32:
  match bytes:
    case Nil{}:
      n
    case x <> xs:
      checksum(xs, (U32.xor(n,x) * 16777619 : U32))

def encode(face: F.Face, id: U32) -> List<&2, U32>:
  F.Face{asc, desc, gs} = face
  +body = num(asc, num(desc, glyphs(gs, [255])))
  66 <> 66 <> 70 <> 1 <> id <> word(checksum(body, 2166136261), body)

def float(bits: U32) -> F32:
  U32{data} = bits
  F32{data}

def at(xs: List<&2, U32>, offset: U32) -> F32:
  float(F.B.at32(F.B.drop(xs, offset)))

def entries(fuel: Nat, xs: List<&2, U32>, q: F.Quads, +gs: List<&2, F.Glyph>,
  asc: F32, desc: F32) -> Maybe<&2, F.Face>:
  match fuel xs q:
    case _ 255 <> Nil{} F.QNil{}:
      expected = (256 + F.Extra.len(F.Extra.all()) : U32)
      Bool.pick(Maybe<&2, F.Face>, Nat.is_eq(List.length(&2, F.Glyph, gs), U32.to_nat(expected)),
        Some{F.Face{asc, desc, gs}}, None{})
    case 1n+n 0 <> +tail shape:
      entries(n, F.B.drop(tail,4), F.QNil{}, F.Glyph{at(tail,0),shape} <> gs, asc, desc)
    case 1n+n 1 <> +tail shape:
      entries(n, F.B.drop(tail,24), F.QCon{at(tail,0),at(tail,4),at(tail,8),
        at(tail,12),at(tail,16),at(tail,20),shape}, gs, asc, desc)
    case _ _ _:
      None{}

def checked(ok: Bool, +body: List<&2, U32>) -> Maybe<&2, F.Face>:
  match ok:
    case True{}:
      entries(24000n, F.B.drop(body,8), F.QNil{}, [], at(body,0), at(body,4))
    case False{}:
      None{}

def decode(bytes: List<&2, U32>, id: U32) -> Maybe<&2, F.Face>:
  match bytes:
    case 66 <> 66 <> 70 <> 1 <> slot <> +rest:
      +body = F.B.drop(rest,4)
      checked(U32.is_eq(slot,id) && U32.is_eq(F.B.at32(rest), checksum(body,2166136261)), body)
    case _:
      None{}

def finish(pair: File & Result<&1, &1, U32 & String, List<&2, U32>>, id: U32) -> IO(Maybe<&2, F.Face>):
  (f, r) = pair
  do IO<Maybe<&2, F.Face>>:
    File.close(f)
    return decode(Result.default(&1, &1, U32 & String, List<&2, U32>, r, []), id)

def opened(r: Result<&1, &1, U32 & String, File>, id: U32) -> IO(Maybe<&2, F.Face>):
  match r:
    case Fail{reason}:
      IO.pure(Maybe<&2, F.Face>, None{})
    case Done{file}:
      do IO<Maybe<&2, F.Face>>:
        data : File & Result<&1, &1, U32 & String, List<&2, U32>> <- File.read_bytes(file, 524288)
        finish(data, id)

def read(path: String, id: U32) -> IO(Maybe<&2, F.Face>):
  do IO<Maybe<&2, F.Face>>:
    r : Result<&1, &1, U32 & String, File> <- File.open(path, "r")
    opened(r, id)

def fallback(got: Maybe<&2, F.Face>, path: String) -> IO(F.Face):
  match got:
    case Some{face}:
      IO.pure(F.Face, face)
    case None{}:
      F.Face.load(path)

def load(+prefix: String, id: U32) -> IO(F.Face):
  do IO<F.Face>:
    packed : Maybe<&2, F.Face> <- read(prefix ++ ".bbf", id)
    fallback(packed, prefix ++ ".ttf")
