# A local test pattern. Pixel centres sample a 1000 x 600 landscape.
# The sun and its reflection move. The mountains, clouds and water mask them.
import Base

type View is Data:
  View{w: U32, h: U32, u: U32, pos: U32}

# Window.size gives pixels. pos is measured in thousandths of the width.
def view(w: U32, h: U32, u: U32, pos: U32) -> View:
  View{w, h, u, U32.min(pos, 1000)}

def depth(v: View) -> Nat:
  View{w, h, u, p} = v
  (1n + U32.log2((U32.max(w, h) - 1 : U32)) : Nat)

def sun_x(+w: U32, p: U32) -> U32:
  ((w * p + 500) / 1000 : U32)

def sun_y(h: U32, +p: U32) -> U32:
  +d = (U32.max(p, 500) - U32.min(p, 500) : U32)
  (h * (235 + d * d / 1000) / 1000 : U32)

def radius(w: U32, h: U32) -> U32:
  (U32.min(w, h) / 10 : U32)

def horizon(h: U32) -> U32:
  (h * 64 / 100 : U32)

def rgb(r: U32, g: U32, b: U32) -> U32:
  (r << 16n .|. g << 8n .|. b : U32)

def pick(b: Bool, yes: U32, no: U32) -> U32:
  Bool.pick(U32, b, yes, no)

def mix(+a: U32, +b: U32, +t: U32) -> U32:
  +v = (256 - t : U32)
  +rb : U32 = 16711935
  +g : U32 = 65280
  (((((a .&. rb) * v + (b .&. rb) * t) >> 8n) .&. rb)
    .|. ((((a .&. g) * v + (b .&. g) * t) >> 8n) .&. g) : U32)

def noise(+n: U32) -> U32:
  +a = ((n .^. (n >> 16n)) * 2246822519 : U32)
  +b = ((a .^. (a >> 13n)) * 3266489917 : U32)
  (b .^. (b >> 16n) : U32)

def delta(+x: U32, +y: U32) -> U32:
  (U32.max(x, y) - U32.min(x, y) : U32)

# Piecewise linear ridges at three frequencies. All coordinates are positive.
def wave(+x: U32, +period: U32) -> U32:
  delta((x % (period * 2) : U32), period)

def ridge(+x: U32) -> U32:
  (wave(x, 106) / 2 + wave(x, 29) / 3 + wave(x, 11) / 3 : U32)

def peaks(+x: U32) -> U32:
  (330 - wave((x + 371 : U32), 352) / 5 - ridge((x + 16 : U32)) - wave((x + 47 : U32), 83) / 2 : U32)

def hills(+x: U32) -> U32:
  (360 - wave((x + 180 : U32), 420) / 6 - ridge((x + 108 : U32)) * 2 / 3 : U32)

def forest(+x: U32) -> U32:
  +a = (x + 21 : U32)
  +tree = ((noise((a / 8 : U32)) % 17 + 5) * wave(a, 4) / 4 : U32)
  (453 - delta(x, 560) * 3 / 8 - ridge((x + 58 : U32)) / 2 - tree : U32)

def bird(x: U32, +y: U32, cx: U32, +cy: U32, +width: U32) -> Bool:
  +dx = delta(x, cx)
  +dy = ((width - U32.min(width, dx)) * (width - U32.min(width, dx)) / (width * 2) : U32)
  ((dx < width) && (y >= cy + dy) && (y <= cy + dy + 1) : U32)

def land(+x: U32, +y: U32, sky: U32) -> U32:
  +birds = bird(x, y, 361, 146, 11) || bird(x, y, 390, 133, 8) || bird(x, y, 412, 149, 6)
  +back = pick((y >= peaks(x) : U32), rgb(181, 109, 112), sky)
  +mid = pick((y >= hills(x) : U32), rgb(109, 94, 120), back)
  +low = pick((y >= 377 - delta(x, 490) / 10 - ridge((x + 80 : U32)) / 3 : U32), rgb(66, 83, 103), mid)
  pick(birds || (y >= forest(x) : U32), rgb(32, 63, 75), low)

def clouds(+x: U32, +y: U32) -> Bool:
  (((y >= 107) && (y < 111) && (x > 74) && (x < 323))
    || ((y >= 100) && (y < 108) && (x > 137) && (x < 229))
    || ((y >= 116) && (y < 119) && (x > 265) && (x < 394))
    || ((y >= 158) && (y < 162) && (x > 668) && (x < 943))
    || ((y >= 152) && (y < 159) && (x > 754) && (x < 882))
    || ((y >= 173) && (y < 176) && (x > 588) && (x < 761)) : U32)

def sky(+x: U32, +y: U32, +dx: U32, +dy: U32, +r: U32) -> U32:
  +d = (dx * dx + dy * dy : U32)
  +sun = (d < r * r : U32)
  +base = mix(rgb(221, 97, 90), rgb(255, 222, 151), U32.min(256, (y * 256 / 262 : U32)))
  +disc = pick(sun, rgb(255, 248, 206), base)
  land(x, y, pick(clouds(x, y), mix(disc, rgb(255, 227, 177), 150), disc))

# A static foreground crosses the reflected light as it moves.
def sail(+x: U32, +y: U32, +water: U32) -> U32:
  +mast = ((x >= 321) && (x <= 323) && (y >= 405) && (y <= 470) : U32)
  +left = ((y >= 409) && (y <= 463) && (x <= 318) && (x * 5 + y * 3 >= 2817) : U32)
  +right = ((y >= 421) && (y <= 463) && (x >= 326) && (x + 95 <= y) : U32)
  +hull = ((y >= 468) && (y <= 476) && (x + 182 >= y) && (x + y <= 838) : U32)
  +wake = ((y >= 479) && (y < 503) && (y % 5 < 2) && (delta(x, 323) + y < 514) : U32)
  +boat = pick(left, rgb(255, 245, 210), pick(right, rgb(225, 104, 65), water))
  pick(hull || mast, rgb(17, 41, 55), pick(wake, mix(water, rgb(255, 222, 174), 125), boat))

def lake(+x: U32, +y: U32, dx: U32, r: U32) -> U32:
  +band = (y / 3 : U32)
  +seed = noise(band)
  +ripple = (noise(((x + seed % 53) / 54 + band * 73 : U32)) % 22 : U32)
  +low = U32.min(256, ((y - 384) * 256 / 216 + ripple : U32))
  +water = mix(rgb(240, 162, 113), rgb(49, 87, 103), low)
  +shine = (dx * 100 < r * (seed % 105 + 14) : U32)
  +shore = (y < 384 + (384 - U32.min(384, forest(x))) / 3 + ripple / 5 : U32) && (forest(x) < 384 : U32)
  +glow = pick(shine && (y % 3 > 0 : U32), mix(rgb(255, 242, 171), rgb(253, 170, 102), low), water)
  sail(x, y, pick(shore, rgb(32, 63, 75), glow))

# Only one side of the horizon is evaluated per sample.
def shade(wet: Bool, +x: U32, +y: U32, dx: U32, dy: U32, r: U32) -> U32:
  match wet:
    case False{}:
      sky(x, y, dx, dy, r)
    case True{}:
      lake(x, U32.max(384, y), dx, r)

def pixel(v: View, +x: U32, +y: U32) -> U32:
  View{+w, +h, u, +p} = v
  shade((y >= horizon(h) : U32), ((x * 1000 + 500) / w : U32), ((y * 600 + 300) / h : U32),
    delta(x, sun_x(w, p)), delta(y, sun_y(h, p)), radius(w, h))
