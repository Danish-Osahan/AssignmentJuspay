// State.res — every change the app can make, as data (`action`),
// and ONE pure function that applies it (`reducer`): (state, action) => newState.
open Types

type action =
  | SelectSprite(string)
  | AddSprite
  | AddBlock(block) // append to selected sprite's script
  | UpdateBlock(Script.parent, int, block) // edited an input inside a block
  | RemoveBlock(Script.parent, int)
  | InsertBlock(Script.parent, int, block) // dropped from palette at a spot
  | MoveBlock((Script.parent, int), (Script.parent, int)) // dragged within script
  | Play // load every sprite's script into its program
  | Stop
  | Tick(float) // advance all sprites by dt seconds (sent ~30x/second while running)
  | DeleteSprite(string)
  | LoadDemo // reset to the two-cat hero demo
  | Reset // stop + put every sprite back where it was when Play was pressed (scripts kept)

let init = {sprites: demoSprites, selectedId: "s1", running: false, touching: [], swaps: 0, start: []}

// Apply `f` to the selected sprite's script, leave other sprites alone.
// While running, edits apply live: whoever is running this script restarts it
// (after a hero swap that may be a different sprite).
let editSelected = (state, f) => {
  let id = state.selectedId
  let sprites = state.sprites->Array.map(sp => sp.id == id ? {...sp, script: f(sp.script)} : sp)
  let edited = sprites->Array.find(sp => sp.id == id)
  let sprites = switch (state.running, edited) {
  | (true, Some({script})) =>
    sprites->Array.map(sp =>
      sp.playing == id ? {...sp, bubble: None, program: Engine.load(script)} : sp
    )
  | _ => sprites
  }
  {...state, sprites}
}

// Next free number for an id like "s7": highest existing + 1 (safe after deletes).
let nextNumber = sprites =>
  sprites->Array.reduce(0, (m, sp) =>
    Math.Int.max(m, sp.id->String.slice(~start=1)->Int.fromString->Option.getOr(0))
  ) + 1

// Deterministic "random-looking" spot: reducers must be pure, so no Math.random here.
let newSprite = n => {
  id: `s${Int.toString(n)}`,
  name: `Sprite ${Int.toString(n)}`,
  x: Int.toFloat(mod(n * 137, 360) - 180),
  y: Int.toFloat(mod(n * 89, 240) - 120),
  dir: 90.,
  bubble: None,
  script: [],
  program: list{},
  playing: `s${Int.toString(n)}`,
}

let rec reducer = (state, action) =>
  switch action {
  | SelectSprite(id) => {...state, selectedId: id}
  | AddSprite =>
    let sp = newSprite(nextNumber(state.sprites))
    {...state, sprites: [...state.sprites, sp], selectedId: sp.id}
  | AddBlock(b) => state->editSelected(s => Script.append(s, b))
  | UpdateBlock(parent, index, b) => state->editSelected(s => Script.replace(s, ~parent, ~index, b))
  | RemoveBlock(parent, index) => state->editSelected(s => Script.remove(s, ~parent, ~index))
  | InsertBlock(parent, index, b) => state->editSelected(s => Script.insert(s, ~parent, ~index, b))
  | MoveBlock(from, to_) => state->editSelected(s => Script.move(s, ~from, ~to_))
  | Play => {
      ...state,
      running: true,
      sprites: state.sprites->Array.map(sp => {
        ...sp,
        bubble: None,
        program: Engine.load(sp.script),
        playing: sp.id,
      }),
      // sprites already overlapping at start don't count as a new collision
      touching: Hero.pairs(state.sprites),
      swaps: 0,
      start: state.sprites->Array.map(sp => (sp.id, sp.x, sp.y, sp.dir)),
    }
  | Stop => {
      ...state,
      running: false,
      sprites: state.sprites->Array.map(sp => {...sp, bubble: None, program: list{}, playing: sp.id}),
    }
  | Tick(_) if !state.running => state // late tick after Stop: ignore
  | Tick(dt) =>
    // 1. everyone runs one tick   2. new collisions swap animations
    let stepped = state.sprites->Array.map(sp => Engine.step(sp, dt))
    let (sprites, touching, n) = Hero.resolve(stepped, state.touching)
    {
      ...state,
      sprites,
      touching,
      swaps: state.swaps + n,
      running: !(sprites->Array.every(Engine.isDone)), // everyone finished -> stop
    }
  | DeleteSprite(_) if Array.length(state.sprites) <= 1 => state // keep at least one
  | DeleteSprite(id) =>
    let sprites = state.sprites->Array.filter(sp => sp.id != id)
    let selectedId = switch sprites[0] {
    | Some(first) if id == state.selectedId => first.id
    | _ => state.selectedId
    }
    {...state, sprites, selectedId}
  | LoadDemo => init
  | Reset =>
    let stopped = reducer(state, Stop)
    {
      ...stopped,
      swaps: 0,
      sprites: stopped.sprites->Array.map(sp =>
        switch state.start->Array.find(((id, _, _, _)) => id == sp.id) {
        | Some((_, x, y, dir)) => {...sp, x, y, dir}
        | None => sp // added after Play: no start spot, leave it
        }
      ),
    }
  }
