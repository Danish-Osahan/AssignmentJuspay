// Hero.res — the hero feature: when two sprites COLLIDE, they SWAP animations.
// Pure functions only: sprites in -> sprites out.
//
// "Swap animations" = each sprite starts running the OTHER one's animation (script)
// from the top — the way a Scratch sprite runs a script: from its first block.
// So even if one sprite had already finished, the other still gets its full animation.
//   playing = whose script a sprite is running (lets the UI show the swap)
// The scripts in the editor are never changed, so pressing Play again starts fresh.
open Types

let radius = 24. // body radius in stage px (sprite box is 64)

let touching = (a, b) => Math.hypot(a.x -. b.x, a.y -. b.y) < 2. *. radius

// Every pair of sprites touching right now, as (idA, idB) with A before B.
// ponytail: O(n²) pair check, fine for a handful of sprites; spatial grid if hundreds.
let pairs = sprites =>
  sprites
  ->Array.mapWithIndex((a, i) =>
    sprites
    ->Array.slice(~start=i + 1)
    ->Array.filterMap(b => touching(a, b) ? Some((a.id, b.id)) : None)
  )
  ->Array.flat

let swap = (sprites, (idA, idB)) => {
  let find = id => sprites->Array.find(s => s.id == id)
  let scriptOf = id => find(id)->Option.mapOr([], s => s.script)
  // sprite starts running `owner`'s script from the top (old bubble belongs to the old run)
  let start = (s, owner) => {...s, playing: owner, bubble: None, program: Engine.load(scriptOf(owner))}
  switch (find(idA), find(idB)) {
  | (Some(a), Some(b)) =>
    sprites->Array.map(s =>
      if s.id == idA {
        start(s, b.playing)
      } else if s.id == idB {
        start(s, a.playing)
      } else {
        s
      }
    )
  | _ => sprites
  }
}

// Swap only pairs that START touching this tick (were apart last tick).
// Without this, two overlapping sprites would swap back and forth every tick.
// Returns (sprites, pairs touching now, how many swaps happened).
let resolve = (sprites, wasTouching) => {
  let now = pairs(sprites)
  let fresh = now->Array.filter(p => !(wasTouching->Array.some(q => q == p)))
  (fresh->Array.reduce(sprites, swap), now, Array.length(fresh))
}
