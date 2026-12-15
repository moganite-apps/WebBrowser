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

def value(a: U32, b: U32, c: U32, d: U32) -> F32:
  float((a << 24n .|. b << 16n .|. c << 8n .|. d : U32))

type Parts is Data:
  Parts{tail: List<&2, U32>, q: F.Quads, gs: List<&2, F.Glyph>}

# A record may cross an IO boundary. Retain at most 24 incomplete bytes.
def unpack(xs: List<&2, U32>, q: F.Quads, gs: List<&2, F.Glyph>) -> Parts:
  match xs:
    case 0 <> a <> b <> c <> d <> rest:
      unpack(rest, F.QNil{}, F.Glyph{value(a,b,c,d),q} <> gs)
    case 1 <> a0 <> a1 <> a2 <> a3 <> b0 <> b1 <> b2 <> b3 <> c0 <> c1 <> c2 <> c3 <>
        d0 <> d1 <> d2 <> d3 <> e0 <> e1 <> e2 <> e3 <> f0 <> f1 <> f2 <> f3 <> rest:
      unpack(rest, F.QCon{value(a0,a1,a2,a3),value(b0,b1,b2,b3),value(c0,c1,c2,c3),
        value(d0,d1,d2,d3),value(e0,e1,e2,e3),value(f0,f1,f2,f3),q}, gs)
    case tail:
      Parts{tail,q,gs}

type Stream is Data:
  Reading{parts: Parts, hash: U32}
  End{parts: Parts, hash: U32}
  Bad{}

def next(+p: Parts, h: U32) -> Stream:
  Parts{tail, q, gs} = p
  Bool.pick(Stream, Nat.is_le(List.length(&2,U32,tail),24n), Reading{p,h}, Bad{})

def feed(parts: Parts, hash: U32, bytes: List<&2, U32>) -> Stream:
  Parts{carry, shape, gs} = parts
  match bytes:
    case Nil{}:
      End{Parts{carry,shape,gs},hash}
    case +h <> +tail:
      next(unpack(List.append(&2,U32,carry,h <> tail),shape,gs),checksum(h <> tail,hash))

def chunk(pair: File & Result<&1, &1, U32 & String, List<&2, U32>>, p: Parts,
  h: U32, k: File -> Stream -> IO(Stream)) -> IO(Stream):
  (file,r) = pair
  match r:
    case Fail{why}:
      k(file,Bad{})
    case Done{bytes}:
      k(file,feed(p,h,bytes))

def pump(n: Nat, file: File, state: Stream) -> IO(Stream):
  match n state:
    case 1n+m Reading{parts,hash}:
      do IO<Stream>:
        data : File & Result<&1, &1, U32 & String, List<&2,U32>> <- File.read_bytes(file,8192)
        chunk(data,parts,hash,f => s => pump(m,f,s))
    case _ result:
      do IO<Stream>:
        File.close(file)
        return result

def finish(stream: Stream, +header: List<&2,U32>, id: U32) -> Maybe<&2,F.Face>:
  match stream header:
    case End{Parts{255 <> Nil{},F.QNil{},+gs},hash} 66 <> 66 <> 70 <> 1 <> slot <> +rest:
      expected = (256 + F.Extra.len(F.Extra.all()) : U32)
      ok = Nat.is_eq(List.length(&2,U32,rest),12n) && U32.is_eq(id,slot) && U32.is_eq(hash,F.B.at32(rest))
        && Nat.is_eq(List.length(&2,F.Glyph,gs),U32.to_nat(expected))
      Bool.pick(Maybe<&2,F.Face>,ok,Some{F.Face{float(F.B.at32(F.B.drop(rest,4))),
        float(F.B.at32(F.B.drop(rest,8))),gs}},None{})
    case _ _:
      None{}

def start(pair: File & Result<&1,&1,U32 & String,List<&2,U32>>, id: U32) -> IO(Maybe<&2,F.Face>):
  (file,r) = pair
  +header = Result.default(&1,&1,U32 & String,List<&2,U32>,r,[])
  hash = checksum(F.B.drop(header,9),2166136261)
  do IO<Maybe<&2,F.Face>>:
    state : Stream <- pump(65n,file,Reading{Parts{[],F.QNil{},[]},hash})
    return finish(state,header,id)

def opened(r: Result<&1, &1, U32 & String, File>, id: U32) -> IO(Maybe<&2, F.Face>):
  match r:
    case Fail{reason}:
      IO.pure(Maybe<&2, F.Face>, None{})
    case Done{file}:
      do IO<Maybe<&2, F.Face>>:
        header : File & Result<&1, &1, U32 & String, List<&2, U32>> <- File.read_bytes(file,17)
        start(header,id)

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

def load(packed: String, source: String, id: U32) -> IO(F.Face):
  do IO<F.Face>:
    got : Maybe<&2, F.Face> <- read(packed, id)
    fallback(got, source)

# A measurement labelled "ready" must use the prepared resources.
def required(got: Maybe<&2, F.Face>) -> IO(F.Face):
  match got:
    case Some{face}:
      IO.pure(F.Face, face)
    case None{}:
      IO.die(F.Face, 1, "Run Prepare before measuring prepared fonts")

def require(path: String, id: U32) -> IO(F.Face):
  do IO<F.Face>:
    got : Maybe<&2, F.Face> <- read(path, id)
    required(got)
