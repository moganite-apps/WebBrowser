# Offline checks for the isolated decoder, its admission limits and the wire format.
import Base
import ./Photo.bend as T
import ./PhotoCodec.bend as C
import gralha-bytes@0.1.0.1/bytes.bend as B
import gralha-image@0.1.0.1/image.bend as I

def check(ok: Bool, why: String) -> IO(Unit):
  match ok:
    case True{}: IO.pure(Unit,Unit{})
    case False{}: IO.die(Unit,1,why)

def absent(x: Maybe<&2,Image>) -> Bool:
  match x:
    case None{}: True{}
    case _: False{}

def roundtrip(v: Maybe<&2,Image>) -> Bool:
  match v:
    case Some{Qua{Pix{0},Pix{16777215},Pix{65535},Pix{66051}}}: True{}
    case _: False{}

def pixel(v: Maybe<&2,Image>) -> Bool:
  match v:
    case Some{Pix{0}}: True{}
    case _: False{}

def main() -> IO(Unit):
  +wire = T.pack(Qua{Pix{0},Pix{16777215},Pix{65535},Pix{66051}},"")
  src = B.base64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=")
  png = C.output(T.Asset{"",1,1,0},C.decode("image/png",src))
  do IO<Unit>:
    check(C.budget(512,512) && Bool.not(C.budget(513,512) || C.budget(1025,1) || C.budget(1,0)),"source bounds")
    check(T.valid(384,256) && T.valid(450,175) && Bool.not(T.valid(385,256) || T.valid(1,257) || T.valid(497,1)),"slot bounds")
    check(T.local("https://site.test/a","https://site.test/b") && Bool.not(T.local("https://site.test/a","http://site.test/b") || T.local("https://site.test/a","https://site.test:8443/b")),"origin")
    check(roundtrip(T.done(T.read(1n,wire))),"pixel order")
    check(absent(T.done(T.read(0n,wire))) && absent(T.done(T.read(1n,wire ++ "."))) && absent(T.done(T.read(2n,"."))),"bad wire")
    check(U32.is_eq(C.matte(I.Color{0.0,0.0,0.0,0.0},66051),66051),"transparent pixel")
    check(pixel(T.done(T.read(0n,png))),"PNG decode")
    check(String.is_empty(C.output(T.Asset{"",1,1,0},C.decode("image/jpeg",B.base64("/9j/2Q==")))),"truncated JPEG")
    IO.print("photo codec ok")
