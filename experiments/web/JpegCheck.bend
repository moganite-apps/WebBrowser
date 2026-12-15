# Compare every byte of a padded plane, including the first and last row
# of every block. No network, compressed fixture or reference screenshot.
import Base
import ./JpegBlocks.bend as Fast
import gralha-jpeg-decode@0.1.0.1/jpeg.bend as J
import gralha-bytes@0.1.0.1/bytes.bend as B

def data(n: Nat, +seed: U32, out: B.Bytes) -> B.Bytes:
  match n:
    case 0n: out
    case 1n++m:
      +v = (seed * 1664525 + 1013904223 : U32)
      signed = (((v >> 21n) % 23) - 11 : U32)
      data(m,v,B.bytes.set(out,U32.from_nat(m),signed))

def quant(n: Nat, out: B.Bytes) -> B.Bytes:
  match n:
    case 0n: out
    case 1n++m:
      +i = U32.from_nat(m)
      quant(m,B.bytes.set(out,i,(1 + i % 17 : U32)))

def equal(n: Nat, +a: B.Bytes, +b: B.Bytes) -> Bool:
  match n:
    case 0n: True{}
    case 1n++m:
      +i = U32.from_nat(m)
      U32.is_eq(B.bytes.get(a,i),B.bytes.get(b,i)) && equal(m,a,b)

def result(ok: Bool) -> IO(Unit):
  match ok:
    case True{}: IO.pure(Unit,Unit{})
    case False{}: IO.die(Unit,1,"JPEG sample mismatch")

def compare(+src: B.Bytes, +cols: U32, +count: U32) -> IO(Unit):
  +q = quant(64n,B.bytes.zero(64))
  +n = (count * 64 : U32)
  +base = B.bytes.zero(n)
  +a = J.jpeg.idct.blocks(U32.to_nat(count),0,cols,src,q,base)
  +b = Fast.blocks(U32.to_nat(count),0,cols,src,q,Fast.basis(),base)
  result(equal(U32.to_nat(n),a,b))

def main() -> IO(Unit):
  do IO<Unit>:
    compare(B.bytes.zero(64),1,1)
    compare(B.bytes.set(B.bytes.zero(64),0,99999),1,1)
    compare(B.bytes.set(B.bytes.zero(64),0,(0 - 99999 : U32)),1,1)
    compare(data(960n,17,B.bytes.zero(960)),5,15)
    compare(data(1536n,53,B.bytes.zero(1536)),8,24)
    IO.print("PASS JPEG samples, signed coefficients, clipping and padded strides")
