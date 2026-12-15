# The cursor sits between the two strings. Selection covers the whole address.
import Base

type Edit is Data:
  Edit{before: String, after: String, selected: Bool}

def value(e: Edit) -> String:
  Edit{a,b,s} = e
  a ++ b

def select(+s: String) -> Edit:
  Edit{s,"",Bool.not(String.is_empty(s))}

def insert(e: Edit, text: String) -> Edit:
  Edit{a,b,+all} = e
  +left = Bool.pick(String,all,"",a)
  +right = Bool.pick(String,all,"",b)
  room = Nat.sub(2048n,Nat.add(String.length(left),String.length(right)))
  Edit{left ++ String.take(text,room),right,False{}}

def move(code: U32, all: Bool, +a: String, +b: String, +n: Nat) -> Edit:
  match code all:
    case 63234 True{}:
      Edit{"",a ++ b,False{}}
    case 63235 True{}:
      Edit{a ++ b,"",False{}}
    case 63234 False{}:
      Edit{String.take(a,n),String.drop(a,n) ++ b,False{}}
    case 63235 False{}:
      Edit{a ++ String.take(b,1n),String.drop(b,1n),False{}}
    case 63273 _:
      Edit{"",a ++ b,False{}}
    case 63275 _:
      Edit{a ++ b,"",False{}}
    case 63272 True{}:
      Edit{"","",False{}}
    case 63272 False{}:
      Edit{a,String.drop(b,1n),False{}}
    case 127 True{}:
      Edit{"","",False{}}
    case 8 True{}:
      Edit{"","",False{}}
    case 127 False{}:
      Edit{String.take(a,n),b,False{}}
    case 8 False{}:
      Edit{String.take(a,n),b,False{}}
    case _ s:
      Edit{a,b,s}

def key(code: U32, e: Edit) -> Edit:
  Edit{+a,b,all} = e
  move(code,all,a,b,Nat.sub(String.length(a),1n))
