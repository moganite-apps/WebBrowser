# Offline, same compressed input for every run. The first line is timing
# metadata in ms. Compare the remaining bytes as well as the CPU time.
import Base
import ./JpegBlocks.bend as Fast
import gralha-jpeg-decode@0.1.0.1/jpeg.bend as J
import gralha-bytes@0.1.0.1/bytes.bend as B
import gralha-image@0.1.0.1/image.bend as I
import ./Photo.bend as T
import ./PhotoCodec.bend as C
import ../redraw/Timing.bend as M

def transform(f: J.JPEGFrame, ref: Bool) -> List<&2,J.JPEGComponent>:
  J.JPEGFrame{w,h,hm,vm,p,cs,q,hs,r,a,v} = f
  match ref:
    case True{}: J.jpeg.idct.components(cs,q)
    case False{}: Fast.components(cs,q)

def paint(f: J.JPEGFrame, xs: List<&2,J.JPEGComponent>) -> I.Picture:
  J.JPEGFrame{+w,+h,hm,vm,p,+cs,q,hs,r,+a,v} = f
  +depth = I.picture.depth(U32.max(w,h),1,0n)
  adobe = Bool.pick(U32,U32.is_eq(a,255) && J.jpeg.rgb.ids(cs),0,a)
  I.Picture{w,h,depth,J.jpeg.paint(U32.to_nat((w * h : U32)),0,w,h,hm,vm,xs,adobe,depth,I.Flat{I.clear()})}

def picture(direct: Bool, f: J.JPEGFrame, xs: List<&2,J.JPEGComponent>) -> C.Picture:
  match direct:
    case True{}: C.planes(f,xs)
    case False{}: C.raster(paint(f,xs))

def ms(b: Nat, a: Nat) -> String:
  U32.show(M.elapsed(b,a))

def check(ok: Bool, message: String) -> IO(Unit):
  match ok:
    case True{}: IO.pure(Unit,Unit{})
    case False{}: IO.die(Unit,1,message)

def run(ref: Bool, direct: Bool, path: String, k: T.Asset) -> IO(Unit):
  do IO<Unit>:
    +start : Nat <- IO.now()
    +src : B.Bytes <- IO.try(B.Bytes,B.bytes.read(path))
    +read : Nat <- IO.now()
    check(C.frame(128n,src,J.jpeg.marker(src,2)),"invalid JPEG header or size")
    +frame : J.JPEGFrame <- IO.pure(J.JPEGFrame,J.jpeg.info(src))
    check(C.valid(frame),"invalid JPEG")
    +scan : Nat <- IO.now()
    planes : List<&2,J.JPEGComponent> <- IO.pure(List<&2,J.JPEGComponent>,transform(frame,ref))
    +idct : Nat <- IO.now()
    pic : C.Picture <- IO.pure(C.Picture,picture(direct,frame,planes))
    +rgb : Nat <- IO.now()
    data : String <- IO.pure(String,C.output(k,pic))
    +end : Nat <- IO.now()
    IO.print(String.join([ms(read,start),ms(scan,read),ms(idct,scan),ms(rgb,idct),ms(end,rgb),ms(end,start)]," "))
    IO.write(data)

def args(xs: List<String>) -> IO(Unit):
  match xs:
    case _ <> +mode <> path <> sw <> sh <> Nil{}:
      +w = Maybe.default(&2,U32,U32.read(sw),0)
      +h = Maybe.default(&2,U32,U32.read(sh),0)
      do IO<Unit>:
        check(T.valid(w,h),"invalid destination")
        check(String.eq(mode,"reference") || String.eq(mode,"blocks") || String.eq(mode,"direct"),"unknown mode")
        run(String.eq(mode,"reference"),String.eq(mode,"direct"),path,T.Asset{"",w,h,16777215})
    case _: IO.die(Unit,1,"expected reference, blocks or direct, JPEG path, width and height")

def main() -> IO(Unit):
  do IO<Unit>:
    xs : List<String> <- IO.args()
    args(xs)
