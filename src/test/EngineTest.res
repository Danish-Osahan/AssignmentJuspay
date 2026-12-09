// Run: npm test — checks the interpreter without any browser.
open Types

let base = {
  id: "t",
  name: "t",
  x: 0.,
  y: 0.,
  dir: 90.,
  bubble: None,
  script: [],
  program: list{},
  playing: "t",
}
let near = (a, b) => Math.abs(a -. b) < 0.001
let start = script => {...base, program: Engine.load(script)}
let rec ticks = (sp, n) => n == 0 ? sp : ticks(Engine.step(sp, Engine.tick), n - 1)

// each motion block takes one beat (0.1 s = 3 ticks)
let seq = start([Move(10.), Turn(90.), Move(5.)])
assert(near(ticks(seq, 1).x, 10.) && ticks(seq, 1).dir == 90.) // 1st block now, 2nd not yet
assert(ticks(seq, 4).dir == 180.) // 2nd block one beat later
let a = ticks(seq, 10)
assert(near(a.x, 10.) && near(a.y, -5.) && Engine.isDone(a)) // turned to face down (180)

// go to
assert(ticks(start([GoTo(30., 40.)]), 1)->(sp => sp.x == 30. && sp.y == 40.))

// repeat 3: three DISTINCT steps, one per beat (your screen recording's case)
let r = start([Repeat(3, [Move(10.)])])
assert(near(ticks(r, 1).x, 10.) && near(ticks(r, 3).x, 10.))
assert(near(ticks(r, 4).x, 20.) && near(ticks(r, 7).x, 30.))
assert(Engine.isDone(ticks(r, 10)) && near(ticks(r, 30).x, 30.))

// forever: 1 second = 10 beats = 100 steps, never done
let f = ticks(start([Repeat(0, [Move(10.)])]), 30)
assert(near(f.x, 100.) && !Engine.isDone(f))

// loops that take no time must not hang the tick
assert(!Engine.isDone(ticks(start([Repeat(0, [])]), 5)))
assert(!Engine.isDone(ticks(start([Repeat(0, [Repeat(3, [])])]), 5)))
assert(!Engine.isDone(ticks(start([Repeat(0, [Say("x", 0.)])]), 5))) // say for 0 s

// say for 1 second: bubble shows, the next block waits, then the bubble hides
let s = start([Say("hi", 1.), Move(5.)])
assert(ticks(s, 1).bubble == Some({kind: Speech, text: "hi"}) && ticks(s, 1).x == 0.)
assert(ticks(s, 29).bubble != None && ticks(s, 29).x == 0.) // still talking
let done = ticks(s, 40)
assert(done.bubble == None && near(done.x, 5.) && Engine.isDone(done))

// think uses a thought bubble
assert(ticks(start([Think("hmm", 1.)]), 1).bubble == Some({kind: Thought, text: "hmm"}))

// stage edge: clamped, not flying off
assert(ticks(start([Move(10000.)]), 1).x == Engine.limitX)

Console.log("Engine tests passed")
