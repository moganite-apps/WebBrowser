# Dimensions, arithmetic, bounds and the existing style representation.
import Base
import ./Calc.bend as M
import ./Variables.bend as X

def assert(ok: Bool, label: String) -> IO(Unit):
  match ok:
    case True{}: IO.pure(Unit,Unit{})
    case False{}: IO.die(Unit,1,"FAIL " ++ label)

def bindings() -> List<&2,X.Binding>:
  [X.Binding{"--Base",X.Literal{"16px"}},X.Binding{"--base",X.Literal{"2em"}},
    X.Binding{"--gap",X.Literal{"50px"}},X.Binding{"--scale",X.Literal{"1.4"}}]

def expect(+s: String, k: String, want: String) -> IO(Unit):
  +actual = Maybe.default(&2,String,M.read(s,k,bindings()),"invalid")
  assert(String.eq(actual,want),s ++ " gave " ++ actual)

def rejects(xs: List<&2,String>) -> IO(Unit):
  match xs:
    case Nil{}: IO.pure(Unit,Unit{})
    case s <> tail:
      do IO<Unit>:
        expect(s,"width","invalid")
        rejects(tail)

def nested(n: Nat) -> String:
  match n:
    case 0n: "1px"
    case 1n+m: "(" ++ nested(m) ++ ")"

def main() -> IO(Unit):
  do IO<Unit>:
    expect("calc(var(--Base) * 1.8)","font-size","28.80px")
    expect("calc(var(--Base)*var(--scale))","font-size","22.40px")
    expect("CALC(1.2 * VAR(--Base))","font-size","19.20px")
    expect("calc(1200px - var(--gap) * 2)","max-width","1100.00px")
    expect("calc(2 * (var(--base) + .5em))","padding","5.00em")
    expect("calc(var(--missing, var(--Base)) / 4)","gap","4.00px")
    expect("calc(12pt + calc(4px / 2))","width","18.00px")
    expect("calc(18px / 3 / 2)","height","3.00px")
    expect("calc(1px / 3 * 3)","width","1.00px")
    expect("calc(4rem - 2rem - 1rem)","width","1.00rem")
    expect("calc(50% + 5%)","width","55.00%")
    expect("calc(12vh / 2)","height","6.00vh")
    expect("calc((2px - 7px) * -2)","padding","10.00px")
    expect("calc(2px - 7px)","left","-5.00px")
    expect("calc(2px - 7px)","padding","0.00px")
    expect("calc(1.25 + .125)","line-height","1.38")
    rejects(["calc(1px + 1em)","calc(100% - 1px)","calc(2px * 2px)","calc(2 / 2px)",
      "calc(1px / 0)","calc(1px + 2)","calc(1 + 2)","calc(8px+ 1px)","calc(8px +1px)",
      "calc(2px-1px)","calc(1.px)","calc(1e300px)","calc(1px/)","calc()","calc((1px)",
      "calc(7px) + (2px)","calc(9999px * 3)","calc(var(--missing))","calc(var(--Base)px)",
      "calc(" ++ nested(12n) ++ ")","calc(" ++ nested(96n) ++ ")"])
    IO.print("PASS dimensional arithmetic, variable operands, precision, invalid input and limits")
