# Prepare once with two Tabs on the index. Every cycle returns to that same link.
import Base
import ./Pages.bend as D

type Step is Data:
  Step{code: U32, expected: D.Route}

def begin() -> List<Event>:
  [Key{9,True{}},Key{9,True{}}]

def route() -> List<&2,Step>:
  [Step{13,D.Market{}}, Step{63233,D.Market{}}, Step{9,D.Market{}},
   Step{13,D.Cinema{}}, Step{63233,D.Cinema{}}, Step{63234,D.Market{}},
   Step{63235,D.Cinema{}}, Step{63234,D.Market{}}, Step{63234,D.Index{}},
   Step{63235,D.Market{}}, Step{63234,D.Index{}}]

def repeat(n: Nat) -> List<&2,Step>:
  match n:
    case 0n:
      []
    case 1n+m:
      List.append(&2,Step,route(),repeat(m))
