// Run: npm test — the hero feature, driven through the real reducer.
open Types

let rec run = (state, n) => n == 0 ? state : run(State.reducer(state, Tick(Engine.tick)), n - 1)
let cat = (state, id) => state.sprites->Array.find(s => s.id == id)->Option.getOrThrow

// Demo: Cat 1 at x=-150 [forever move 10], Cat 2 at x=150 [forever move -10]
let start = State.reducer(State.init, Play)
assert(start.swaps == 0)

// Before meeting: no swap, they approach each other
let early = run(start, 5)
assert(early.swaps == 0 && cat(early, "s1").x > -150. && cat(early, "s2").x < 150.)

// They close 20 px per beat (3 ticks) and meet around tick 37: exactly one swap
let met = run(start, 42)
assert(met.swaps == 1)
assert(cat(met, "s1").playing == "s2" && cat(met, "s2").playing == "s1") // running each other's animation
// BUG 2 regression: the scripts the user wrote are NOT swapped
assert(cat(met, "s1").script == [Repeat(0, [Move(10.)])])
assert(cat(met, "s2").script == [Repeat(0, [Move(-10.)])])

// After the swap they move APART, and don't swap back
let later = run(met, 15)
assert(later.swaps == 1)
assert(cat(later, "s1").x < cat(met, "s1").x) // Cat 1 now goes left
assert(cat(later, "s2").x > cat(met, "s2").x) // Cat 2 now goes right

// Stop + Play restarts: count reset, everyone runs their OWN script again,
// and the cats walk back towards each other and swap again
let replay = State.reducer(State.reducer(later, Stop), Play)
assert(replay.swaps == 0 && cat(replay, "s1").playing == "s1")
assert(run(replay, 120).swaps == 1)

// Bubble regression: Cat 1 says "hi" for 5s, Cat 2 walks into it during the bubble.
// After the swap each starts the OTHER's script: the old bubble goes away,
// Cat 2 starts Cat 1's say (fresh bubble), and it hides when that say ends.
let saying = {
  ...State.init,
  sprites: State.init.sprites->Array.map(s =>
    s.id == "s1" ? {...s, script: [Say("hi", 5.)]} : s
  ),
}
let hit = run(State.reducer(saying, Play), 85) // Cat 2 covers ~260px at 10 per beat: meets ~tick 79
assert(hit.swaps == 1)
assert(cat(hit, "s1").bubble == None) // Cat 1 got Cat 2's walking animation: no bubble
assert(cat(hit, "s2").bubble == Some({kind: Speech, text: "hi"})) // Cat 2 now runs the say
let afterWait = run(hit, 5 * 30 + 5)
assert(cat(afterWait, "s2").bubble == None) // and it disappears when the wait ends

// BUG 4 regression: editing while running applies immediately
let running = run(State.reducer(State.init, Play), 2)
let edited = State.reducer(running, UpdateBlock(list{0}, 0, Move(30.))) // Cat 1: move 10 -> 30
let x0 = cat(edited, "s1").x
assert(cat(run(edited, 1), "s1").x -. x0 == 30.)

// Screen-recording regression: Cat 1 = repeat 3 { move 10 } finishes BEFORE Cat 2 arrives.
// After the collision Cat 2 must still do Cat 1's whole animation: 3 steps of 10, then stop.
let repeat3 = State.reducer(State.init, UpdateBlock(list{}, 0, Repeat(3, [Move(10.)])))
let bump = run(State.reducer(repeat3, Play), 67) // collision tick
assert(bump.swaps == 1 && cat(bump, "s2").playing == "s1")
let bx = cat(bump, "s2").x
let after = run(bump, 30)
assert(cat(after, "s2").x -. bx == 30. && Engine.isDone(cat(after, "s2"))) // 3 × 10, then done
assert(cat(after, "s1").x == -.Engine.limitX) // Cat 1 walks Cat 2's forever -10 to the wall

// Reset: back to the spot each sprite had when Play was pressed, scripts untouched
let moved = run(State.reducer(State.init, Play), 60)
let reset = State.reducer(moved, Reset)
assert(!reset.running && reset.swaps == 0)
assert(cat(reset, "s1").x == -150. && cat(reset, "s2").x == 150.)
assert(cat(reset, "s1").script == cat(State.init, "s1").script)

// Delete: new ids never collide with existing ones
let withThree = State.reducer(State.init, AddSprite) // s3
let deleted = State.reducer(withThree, DeleteSprite("s1"))
let added = State.reducer(deleted, AddSprite)
assert(added.sprites->Array.map(s => s.id) == ["s2", "s3", "s4"])

Console.log("Hero tests passed")
