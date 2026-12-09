// Types.res — the whole app's data model.
// Everything else (UI, drag-drop, interpreter) only transforms these values.

// ---------- Blocks: the "program" a sprite runs ----------
// A variant: a block is exactly ONE of these shapes. The compiler forces
// every `switch` on a block to handle all cases.
type rec block =
  | Move(float) // move N steps along current direction
  | Turn(float) // rotate N degrees (clockwise, like Scratch)
  | GoTo(float, float) // jump to x, y
  | Say(string, float) // speech bubble: text, seconds
  | Think(string, float) // thought bubble: text, seconds
  | Repeat(int, array<block>) // loop body N times; 0 = forever (needed for hero demo)

// A script is just a list of blocks — plain data, no behaviour.
type script = array<block>

// ---------- Running program ----------
// While Play runs, each sprite holds a to-do list of instructions.
// The engine eats it from the front, tick by tick (see Engine.res).
type instr =
  | Run(block) // execute this block
  | Loop(option<int>, array<block>) // iterations left (None = forever), body
  | Wait(float) // seconds left before continuing (a block's beat, or say/think duration)
  | Hide // remove the speech/thought bubble
  | Yield // stop for this tick; continue next tick

// ---------- Sprite: a character on the stage ----------
type bubbleKind = Speech | Thought

type bubble = {
  kind: bubbleKind,
  text: string,
}

type sprite = {
  id: string,
  name: string,
  x: float, // Scratch coords: (0,0) = stage centre, y grows upward
  y: float,
  dir: float, // degrees; 90 = facing right (Scratch convention)
  bubble: option<bubble>, // None = no bubble showing. No null/undefined anywhere.
  script: script,
  program: list<instr>, // empty = idle
  playing: string, // id of the sprite whose script `program` came from (differs after a hero swap)
}

// ---------- App state ----------
type state = {
  sprites: array<sprite>,
  selectedId: string, // whose script is shown in the middle panel
  running: bool, // Play pressed?
  touching: array<(string, string)>, // sprite pairs overlapping last tick (hero feature)
  swaps: int, // how many collision swaps happened this run
  start: array<(string, float, float, float)>, // (id, x, y, dir) when Play was pressed; Reset returns here
}

// ---------- Helpers ----------
// Label shown in the palette / script area for each block.
// Exhaustive switch: add a new block variant and this stops compiling until handled.
let label = block =>
  switch block {
  | Move(_) => "move"
  | Turn(_) => "turn"
  | GoTo(_, _) => "go to"
  | Say(_, _) => "say"
  | Think(_, _) => "think"
  | Repeat(_, _) => "repeat"
  }

// Category decides colour + palette group.
type category = Motion | Looks | Control

let category = block =>
  switch block {
  | Move(_) | Turn(_) | GoTo(_, _) => Motion
  | Say(_, _) | Think(_, _) => Looks
  | Repeat(_, _) => Control
  }

// Example from the PDF hero feature — handy for testing later phases.
let demoSprites = [
  {
    id: "s1",
    name: "Cat 1",
    x: -150.,
    y: 0.,
    dir: 90.,
    bubble: None,
    script: [Repeat(0, [Move(10.)])],
    program: list{},
    playing: "s1",
  },
  {
    id: "s2",
    name: "Cat 2",
    x: 150.,
    y: 0.,
    dir: 90.,
    bubble: None,
    script: [Repeat(0, [Move(-10.)])],
    program: list{},
    playing: "s2",
  },
]
