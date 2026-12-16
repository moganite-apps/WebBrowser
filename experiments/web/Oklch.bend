# Opaque OKLCH to the renderer's 8-bit sRGB colors. The two matrices
# combine the D65 transforms in CSS Color 4. Clip out-of-gamut channels.
import Base

def cube(+x: F32) -> F32:
  (x * x * x : F32)

def channel(v: F32) -> U32:
  +c = F32.clamp(v,0.0,1.0)
  encoded = Bool.pick(F32,(c <= 0.0031308 : F32),(12.92 * c : F32),
    (1.055 * F32.pow(c,0.41666667) - 0.055 : F32))
  F32.to_u32(F32.round((encoded * 255.0 : F32)))

def rgb(+light: F32, +chroma: F32, hue: F32) -> U32:
  +angle = (hue * F32.pi() / 180.0 : F32)
  +a = (chroma * F32.cos(angle) : F32)
  +b = (chroma * F32.sin(angle) : F32)
  +l = cube((light + 0.39633778 * a + 0.21580376 * b : F32))
  +m = cube((light - 0.10556135 * a - 0.06385417 * b : F32))
  +s = cube((light - 0.08948418 * a - 1.29148555 * b : F32))
  red = channel((4.07674166 * l - 3.30771159 * m + 0.23096993 * s : F32))
  green = channel((2.60975740 * m - 1.26843800 * l - 0.34131940 * s : F32))
  blue = channel((1.70761470 * s - 0.00419609 * l - 0.70341861 * m : F32))
  (red * 65536 + green * 256 + blue : U32)

def amount(x: Maybe<&2,F32>, scale: F32) -> Maybe<&2,F32>:
  match x:
    case Some{v}: Some{(v * scale : F32)}
    case _: None{}

def component(rev: String, scale: F32) -> Maybe<&2,F32>:
  match rev:
    case SCon{'%',tail}: amount(F32.read(String.reverse(tail)),scale)
    case s: F32.read(String.reverse(s))

def degrees(rev: String) -> Maybe<&2,F32>:
  match rev:
    case SCon{'g',SCon{'e',SCon{'d',tail}}}: F32.read(String.reverse(tail))
    case s: F32.read(String.reverse(s))

def convert(ok: Bool, l: F32, c: F32, h: F32, invalid: U32) -> U32:
  match ok:
    case True{}: rgb(l,c,h)
    case False{}: invalid

def color(l: Maybe<&2,F32>, c: Maybe<&2,F32>, h: Maybe<&2,F32>, invalid: U32) -> U32:
  match l c h:
    case Some{+x} Some{+y} Some{+z}:
      ok = ((x >= 0.0) && (x <= 1.0) && (y >= 0.0) && (y <= 1.0) && (z >= (0.0 - 36000.0)) && (z <= 36000.0) : F32)
      convert(ok,x,y,z,invalid)
    case _ _ _: invalid

def visible(s: String) -> Bool:
  Bool.not(String.is_empty(s))

def read(xs: List<&2,String>, invalid: U32) -> U32:
  match xs:
    case l <> c <> h <> Nil{}:
      color(component(String.reverse(l),0.01),component(String.reverse(c),0.004),degrees(String.reverse(h)),invalid)
    case _: invalid

def parse(s: String, invalid: U32) -> U32:
  read(List.filter(~String,~visible,String.split(s,' ')),invalid)
