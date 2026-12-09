// Run: npm test  — fails loudly if a Script helper breaks.
open Types

let s = [Move(1.), Repeat(2, [Turn(5.)])]

let nested = Script.insert(s, ~parent=list{1}, ~index=0, Say("hi", 1.))
assert(nested == [Move(1.), Repeat(2, [Say("hi", 1.), Turn(5.)])])
assert(Script.insert(s, ~parent=list{}, ~index=1, Turn(3.)) == [Move(1.), Turn(3.), Repeat(2, [Turn(5.)])])
assert(Script.remove(s, ~parent=list{}, ~index=0) == [Repeat(2, [Turn(5.)])])
assert(Script.remove(s, ~parent=list{1}, ~index=0) == [Move(1.), Repeat(2, [])])
assert(Script.replace(s, ~parent=list{1}, ~index=0, Turn(9.)) == [Move(1.), Repeat(2, [Turn(9.)])])
assert(s == [Move(1.), Repeat(2, [Turn(5.)])]) // original untouched

Console.log("Script tests passed")

// move: [A, B, Repeat[C]]
let m = [Move(1.), Turn(2.), Repeat(3, [GoTo(0., 0.)])]
assert(Script.move(m, ~from=(list{}, 0), ~to_=(list{}, 2)) == [Turn(2.), Move(1.), Repeat(3, [GoTo(0., 0.)])]) // down, same list
assert(Script.move(m, ~from=(list{}, 1), ~to_=(list{}, 0)) == [Turn(2.), Move(1.), Repeat(3, [GoTo(0., 0.)])]) // up
assert(Script.move(m, ~from=(list{}, 0), ~to_=(list{2}, 1)) == [Turn(2.), Repeat(3, [GoTo(0., 0.), Move(1.)])]) // into repeat (path shifts)
assert(Script.move(m, ~from=(list{2}, 0), ~to_=(list{}, 0)) == [GoTo(0., 0.), Move(1.), Turn(2.), Repeat(3, [])]) // out of repeat
assert(Script.move(m, ~from=(list{}, 2), ~to_=(list{2}, 0)) == m) // repeat into itself: ignored

Console.log("Move tests passed")
