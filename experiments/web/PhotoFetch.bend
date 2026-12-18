# One untrusted image per process. No local paths, cookie jar or referrer.
# Read the original compressed bytes in bounded chunks, without HTTP inflation.
import Base
import bend-kit-http@0.45.1.6/http.bend as Http
import bend-kit-http@0.45.1.6/pure.bend as P
import bend-kit-url@0.4.1.0/url.bend as U
import bend-kit-bytes@0.3.3.3/bytes.bend as Bytes
import ./Address.bend as A
import ./Photo.bend as T
import ./Background.bend as Bg
import ./PhotoCodec.bend as C
import ./Svg.bend as Svg

type Step is Data:
  Next{url: U.Abs}
  End{data: String}

type Chunk is Type:
  More{st: Http.Stream, parts: List<&1,Bytes.Bytes>, room: U32}
  Stop{st: Http.Stream, data: Maybe<&1,Bytes.Bytes>}

def sized(ok: Bool, st: Http.Stream, xs: List<&1,Bytes.Bytes>, room: U32, +n: U32, a: Array<U32>) -> Chunk:
  match ok:
    case True{}: More{st,Bytes.Bytes{n,a} <> xs,(room - n : U32)}
    case False{}: Stop{st,None{}}

def count(st: Http.Stream, xs: List<&1,Bytes.Bytes>, +room: U32, b: Bytes.Bytes) -> Chunk:
  Bytes.Bytes{+n,a} = b
  sized(((n > 0) && (n <= room) : U32),st,xs,room,n,a)

def add(xs: List<&1,Bytes.Bytes>, room: U32, pair: Http.Stream & Result<&1,&1,P.Err,Maybe<&1,Bytes.Bytes>>) -> Chunk:
  match pair:
    case Tuple{st,Done{Some{b}}}: count(st,xs,room,b)
    case Tuple{st,Done{None{}}}: Stop{st,Some{Bytes.concat(List.reverse(&1,Bytes.Bytes,xs))}}
    case Tuple{st,Fail{e}}: Stop{st,None{}}

def read(n: Nat, part: Chunk) -> IO(Maybe<&1,Bytes.Bytes>):
  match n part:
    case _ Stop{st,out}:
      do IO<Maybe<&1,Bytes.Bytes>>:
        Http.stream.close(st)
        return out
    case 0n More{st,xs,room}:
      do IO<Maybe<&1,Bytes.Bytes>>:
        Http.stream.close(st)
        return None{}
    case 1n+m More{st,xs,room}:
      do IO<Maybe<&1,Bytes.Bytes>>:
        r : Http.Stream & Result<&1,&1,P.Err,Maybe<&1,Bytes.Bytes>> <- Http.stream.read(st)
        read(m,add(xs,room,r))

def limit(mime: String) -> U32:
  match mime:
    case "image/svg+xml": 24576
    case "image/png": 262144
    case "image/jpeg": 262144
    case _: 0

def decode(asset: T.Asset, mime: String, data: Bytes.Bytes) -> String:
  match mime:
    case "image/svg+xml": Svg.decode(asset,Bytes.to_string(data))
    case other: C.output(asset,C.decode(other,C.buffer(data)))

def finish(asset: T.Asset, mime: String, data: Maybe<&1,Bytes.Bytes>) -> Step:
  match data:
    case None{}: End{""}
    case Some{b}: End{decode(asset,mime,b)}

def redirect(origin: U.Abs, to: Maybe<&2,U.Abs>) -> Step:
  match to:
    case Some{+dest}: Bool.pick(Step,A.same_origin(origin,dest),Next{dest},End{""})
    case _: End{""}

def accept(ok: Bool, move: Bool, +url: U.Abs, dest: String, +mime: String, asset: T.Asset, st: Http.Stream) -> IO(Step):
  match ok move:
    case True{} _:
      do IO<Step>:
        b : Maybe<&1,Bytes.Bytes> <- read(4096n,More{st,[],limit(mime)})
        return finish(asset,mime,b)
    case _ True{}:
      do IO<Step>:
        Http.stream.close(st)
        return redirect(url,A.resolve(url,dest))
    case _ _:
      do IO<Step>:
        Http.stream.close(st)
        return End{""}

def header(asset: T.Asset, url: U.Abs, pair: Http.Stream & P.Res) -> IO(Step):
  (st,P.Res{+code,+hs,empty}) = pair
  +mime = String.trim(U.abs.fst(U.take_to(String.to_lower(P.header(hs,"content-type")),59)))
  length = Maybe.default(&2,U32,U32.read(P.header(hs,"content-length")),0)
  +max = limit(mime)
  ok = U32.is_eq(code,200) && ((max > 0) && (length <= max) : U32)
  accept(ok,P.redirect.code(code),url,P.header(hs,"location"),mime,asset,st)

def open_result(asset: T.Asset, url: U.Abs, r: Result<&1,&1,P.Err,Http.Stream>) -> IO(Step):
  match r:
    case Fail{e}: IO.pure(Step,End{""})
    case Done{st}: header(asset,url,Http.stream.res(st))

def fetch(left: Nat, +asset: T.Asset, step: Step) -> IO(Unit):
  match left step:
    case _ End{body}: IO.write(body)
    case 0n _: IO.pure(Unit,Unit{})
    case 1n+n Next{+url}:
      headers = P.set(P.set(P.empty(),"accept","image/png, image/jpeg, image/svg+xml"),"accept-encoding","identity")
      do IO<Unit>:
        pair : Maybe<&2,P.Jar> & Result<&1,&1,P.Err,Http.Stream> <-
          Http.open.raw.how(P.ModeManual{},None{},"",None{},"GET",A.show(url),headers,Bytes.new(0),2500)
        next : Step <- open_result(asset,url,Http.stream.only(pair))
        fetch(n,asset,next)

def start(eligible: Bool, key: T.Asset, to: Maybe<&2,U.Abs>) -> IO(Unit):
  match eligible to:
    case True{} Some{dest}: fetch(3n,key,Next{dest})
    case _ _: IO.pure(Unit,Unit{})

def fitted(+url: String, w: U32, h: U32, bg: U32, +mode: String, +x: U32, +y: U32, +em: U32, eligible: Bool) -> IO(Unit):
  +cover = String.eq(mode,"cover")
  ok = eligible && (cover || String.eq(mode,"contain")) && Bg.valid_axis(x) && Bg.valid_axis(y)
    && ((em >= 1) && (em <= 96) : U32)
  start(ok,T.Fitted{url,w,h,bg,cover,x,y,em},A.address(url))

def variant(fields: List<&2,String>, +url: String, w: U32, h: U32, bg: U32, eligible: Bool) -> IO(Unit):
  match fields:
    case Nil{}: start(eligible,T.Asset{url,w,h,bg},A.address(url))
    case mode <> x <> y <> em <> Nil{}:
      fitted(url,w,h,bg,mode,Maybe.default(&2,U32,U32.read(x),4294967295),
        Maybe.default(&2,U32,U32.read(y),4294967295),Maybe.default(&2,U32,U32.read(em),0),eligible)
    case _: IO.pure(Unit,Unit{})

def request(xs: List<&2,String>) -> IO(Unit):
  match xs:
    case page <> +url <> width <> height <> color <> fields:
      +w = Maybe.default(&2,U32,U32.read(width),0)
      +h = Maybe.default(&2,U32,U32.read(height),0)
      +bg = Maybe.default(&2,U32,U32.read(color),16777216)
      ok = T.valid(w,h) && (bg < 16777216 : U32) && T.local(page,url)
      variant(fields,url,w,h,bg,ok)
    case _: IO.pure(Unit,Unit{})

def input(pair: File & Result<&1,&1,U32 & String,String>) -> IO(Unit):
  (f,r) = pair
  do IO<Unit>:
    File.close(f)
    raw : String <- IO.pass(String,r)
    request(String.split(raw,'\t'))

def main() -> IO(Unit):
  do IO<Unit>:
    f : File <- IO.try(File,File.open("/dev/stdin","r"))
    pair : File & Result<&1,&1,U32 & String,String> <- File.read(f,4200)
    input(pair)
