import Base

type Input is Data:
  Input{y: F32, cache: Bool, quit: Bool}

def key(state: Input, code: U32, +step: F32, bottom: F32) -> Input:
  Input{y, mode, quit} = state
  match code:
    case 27:
      Input{y, mode, True{}}
    case 99:
      Input{y, Bool.not(mode), quit}
    case 63232:
      Input{(y - 36.0 : F32), mode, quit}
    case 63233:
      Input{(y + 36.0 : F32), mode, quit}
    case 63273:
      Input{0.0, mode, quit}
    case 63275:
      Input{bottom, mode, quit}
    case 63276:
      Input{(y - step : F32), mode, quit}
    case 63277:
      Input{(y + step : F32), mode, quit}
    case 32:
      Input{(y + step : F32), mode, quit}
    case _:
      Input{y, mode, quit}

def event(e: Event, state: Input, scale: F32, step: F32, bottom: F32) -> Input:
  match e state:
    case Close{} Input{y, m, q}:
      Input{y, m, True{}}
    case Key{code, True{}} i:
      key(i, code, step, bottom)
    case Scroll{x, py, dx, dy} Input{y, m, q}:
      Input{(y - dy / scale : F32), m, q}
    case _ i:
      i

def clamp(i: Input, bottom: F32) -> Input:
  Input{y, m, q} = i
  Input{F32.clamp(y, 0.0, bottom), m, q}

def apply(xs: List<Event>, i: Input, +scale: F32, +h: F32, +bottom: F32) -> Input:
  match xs:
    case Nil{}:
      clamp(i, bottom)
    case e <> tail:
      delta = F32.max((h - 48.0 : F32), 1.0)
      apply(tail, clamp(event(e, i, scale, delta, bottom), bottom), scale, h, bottom)

def at(i: Input) -> U32:
  Input{y, m, q} = i
  F32.to_u32(F32.round(y))

def name(cache: Bool) -> String:
  Bool.pick(String, cache, "cache", "fresh")
