# Entries contain only navigation state. The optional layout cache is separate.
import Base
import ./Pages.bend as D

type Entry is Data:
  Entry{route: D.Route, scroll: F32, focus: U32}

type History is Data:
  History{past: List<&2, Entry>, current: Entry, future: List<&2, Entry>}

def first(route: D.Route) -> Entry:
  Entry{route,0.0,0}

def start() -> History:
  History{[],first(D.Index{}),[]}

def route(h: History) -> D.Route:
  History{a,Entry{r,y,f},b} = h
  r

def scroll(h: History) -> F32:
  History{a,Entry{r,y,f},b} = h
  y

def focus(h: History) -> U32:
  History{a,Entry{r,y,f},b} = h
  f

def remember(h: History, y: F32, focus: U32) -> History:
  History{a,Entry{r,old,k},b} = h
  History{a,Entry{r,y,focus},b}

def available(xs: List<&2, Entry>) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case _:
      True{}

def previous(h: History) -> Bool:
  History{a,e,b} = h
  available(a)

def following(h: History) -> Bool:
  History{a,e,b} = h
  available(b)

def back(h: History) -> History:
  match h:
    case History{x <> xs,e,b}:
      History{xs,x,e <> b}
    case other:
      other

def forward(h: History) -> History:
  match h:
    case History{a,e,x <> xs}:
      History{e <> a,x,xs}
    case other:
      other

def visit(h: History, target: D.Route) -> History:
  History{a,e,b} = h
  History{e <> List.take(&2,Entry,a,63n),first(target),[]}
