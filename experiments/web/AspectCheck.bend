# Run from the browser root. "fixtures" writes the local test images.
# "check URL" exercises the actual worker on a loopback HTTP origin.
import Base
import ./Photo.bend as T
import ./Blit.bend as Blit
import ../../../UniiBots/native/window/Png.bend as PNG

def check(ok: Bool, why: String) -> IO(Unit):
  match ok:
    case True{}: IO.pure(Unit,Unit{})
    case False{}: IO.die(Unit,1,why)

def split() -> String:
  # Both paths deliberately extend beyond the source viewport.
  "<svg viewBox='4 2 128 64'><rect x='4' y='0' width='64' height='80' fill='#ff0000'/>"
    ++ "<rect x='68' y='0' width='64' height='80' fill='#0000ff'/></svg>"

def key(url: String, mode: Bool, x: U32, y: U32) -> T.Asset:
  T.Fitted{url,64,64,66051,mode,x,y,16}

def read(k: T.Asset, r: Result<&1,&1,U32 & String,U32 & (String & String)>) -> Maybe<&2,Image>:
  match r:
    case Done{Tuple{0,Tuple{out,err}}}: T.done(T.read(T.side(k),out))
    case _: None{}

def fetch(page: String, +k: T.Asset) -> IO(Maybe<&2,Image>):
  do IO<Maybe<&2,Image>>:
    r : Result<&1,&1,U32 & String,U32 & (String & String)> <- Process.run("build/bg/Imagens",[],T.request(page,k),900000,8000)
    return read(k,r)

def color(img: Image) -> U32:
  match img:
    case Pix{c}: c
    case _: 16777216

def pixel(img: Maybe<&2,Image>, side: U32, x: U32, y: U32) -> U32:
  match img:
    case Some{src}: color(Blit.tile(10n,src,side,x,y,1,False{}))
    case _: 16777216

def at(img: Maybe<&2,Image>, x: U32, y: U32, expected: U32) -> Bool:
  U32.is_eq(pixel(img,64,x,y),expected)

def halves(+page: String, +url: String) -> IO(Unit):
  +left = key(url,True{},0,0)
  +right = key(url,True{},3010000,0)
  +center = key(url,True{},3005000,3005000)
  +fit = key(url,False{},3005000,3005000)
  do IO<Unit>:
    check(T.same(center,center) && Bool.not(T.same(left,right) || T.same(center,fit)
      || T.same(fit,T.Asset{url,64,64,66051})),"cache collision")
    +a : Maybe<&2,Image> <- fetch(page,left)
    +b : Maybe<&2,Image> <- fetch(page,right)
    +c : Maybe<&2,Image> <- fetch(page,center)
    +d : Maybe<&2,Image> <- fetch(page,fit)
    +e : Maybe<&2,Image> <- fetch(page,key(url,False{},0,3010000))
    +f : Maybe<&2,Image> <- fetch(page,key(url,False{},7000800,0))
    check(at(a,63,63,16711680) && at(b,0,0,255),"cover anchors " ++ url)
    check(at(c,31,63,16711680) && at(c,32,0,255),"cover seam " ++ url)
    check(at(d,0,15,66051) && at(d,0,16,16711680) && at(d,63,47,255) && at(d,63,48,66051),"contain margins " ++ url)
    check(at(e,0,31,66051) && at(e,0,32,16711680) && at(f,55,0,255) && at(f,56,0,66051),"bottom and negative offsets " ++ url)
    IO.print("PASS cover and contain " ++ url)

# At cover scale the uncropped image would be 64 x 8192 pixels.
def portrait() -> String:
  "<svg width='8' height='1024'><rect width='8' height='512' fill='#ff0000'/>"
    ++ "<rect y='512' width='8' height='512' fill='#0000ff'/></svg>"

def vertical(+page: String, +url: String) -> IO(Unit):
  do IO<Unit>:
    a : Maybe<&2,Image> <- fetch(page,key(url,True{},0,0))
    b : Maybe<&2,Image> <- fetch(page,key(url,True{},0,3010000))
    +c : Maybe<&2,Image> <- fetch(page,key(url,True{},0,3005000))
    check(at(a,63,63,16711680) && at(b,0,0,255) && at(c,0,31,16711680) && at(c,63,32,255),"vertical crop")
    IO.print("PASS tall SVG in a bounded tile")

# Optional baseline JPEG fixture, 239 x 178. The right crop is at scale 1.
def jpeg(+page: String, +url: String) -> IO(Unit):
  do IO<Unit>:
    +a : Maybe<&2,Image> <- fetch(page,T.Asset{url,239,178,66051})
    +b : Maybe<&2,Image> <- fetch(page,T.Fitted{url,128,178,66051,True{},3010000,0,16})
    +c : Maybe<&2,Image> <- fetch(page,T.Fitted{url,239,200,66051,False{},3005000,3005000,16})
    check((pixel(a,256,111,0) < 16777216 : U32) && U32.is_eq(pixel(a,256,111,0),pixel(b,256,0,0))
      && U32.is_eq(pixel(a,256,238,177),pixel(b,256,127,177)),"JPEG right crop")
    check(U32.is_eq(pixel(c,256,113,10),66051) && U32.is_eq(pixel(c,256,113,189),66051)
      && U32.is_eq(pixel(a,256,113,17),pixel(c,256,113,28)),"JPEG containment")
    IO.print("PASS JPEG crop and contain")

def run(args: List<String>) -> IO(Unit):
  match args:
    case _ <> "fixtures" <> Nil{}:
      do IO<Unit>:
        PNG.Png.save("build/aspect/site/split.png",Qua{Pix{16711680},Pix{255},Pix{0},Pix{0}},128,128,64)
        IO.write(split())
    case _ <> "portrait" <> Nil{}: IO.write(portrait())
    case _ <> "check" <> +page <> Nil{}:
      do IO<Unit>:
        halves(page,page ++ "split.png")
        halves(page,page ++ "split.svg")
        vertical(page,page ++ "tall.svg")
    case _ <> "jpeg" <> +page <> Nil{}: jpeg(page,page ++ "sample.jpeg")
    case _: IO.die(Unit,1,"expected fixtures, portrait, check URL/ or jpeg URL/")

def main() -> IO(Unit):
  do IO<Unit>:
    args : List<String> <- IO.args()
    run(args)
