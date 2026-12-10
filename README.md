# Scratch · ReScript — Visual Coding Environment

Juspay ReactJS Challenge: a visual code editor similar to [MIT Scratch](https://scratch.mit.edu/projects/editor/), built with **ReScript React + TailwindCSS**.

Drag blocks into a script, give every sprite its own script, and press **Play**. When two sprites collide they **swap animations** (the hero feature).

**Live demo:** [assignment-juspay-danish.netlify.app](https://assignment-juspay-danish.netlify.app)

![Desktop: just after the hero collision swap](docs/desktop.jpg)

## Setup

Requires Node **20.19+** or **22.12+**.

```bash
npm i
npm start          # compiles ReScript, then serves http://localhost:3000
```

| Command | What it does |
|---|---|
| `npm start` | Compile once and serve on port 3000 (same as the starter project) |
| `npm run res:dev` + `npm run dev` | Development: ReScript watch mode + Vite with hot reload (two terminals) |
| `npm test` | Pure logic tests in Node: script editing, interpreter, hero feature |
| `npm run build` | Production build into `dist/` |

**Quickest check:** press **⇄ Hero demo**, then **▶ Play**.

## Challenge checklist

### 1. Motion animations
- [x] **move ___ steps** — along the sprite's direction (Scratch convention: 90° = right)
- [x] **turn ↻ ___ degrees**
- [x] **go to x: ___ y: ___** — Scratch coordinates: (0, 0) is the stage centre, y points up
- [x] **repeat ___** (under Control) — blocks nest inside it; `0` means *forever*

### 2. Looks animations
- [x] **say ___ for ___ seconds** — speech bubble, hidden when time is up
- [x] **think ___ for ___ seconds** — thought bubble
- [x] **Drag and drop as in Scratch**
  - drag from the palette into the script, at any position or inside a repeat
  - drag script blocks to reorder them, or move them in and out of a repeat
  - drag a block back onto the palette to delete it
  - tap or click a palette block to append it
  - works with **mouse and touch** (pointer events) and auto-scrolls near the screen edge

### 3. Multiple sprites
- [x] **Add sprites** with **+ Add sprite**; delete with ×; select one to edit its script
- [x] Every sprite has **its own script** with all of the blocks above
- [x] **▶ Play starts all sprites together**. Also ■ Stop, and ↺ Reset (back to where Play started)

### 4. Hero feature: collision-based animation swap ⭐
The brief's example is built in. **⇄ Hero demo** loads Cat 1 = `repeat forever { move 10 }` and Cat 2 = `repeat forever { move -10 }`. Press Play: they walk towards each other, collide, swap animations, and walk apart.

Exact rules:
- Each sprite's body is a circle (radius 24). Two sprites **collide on the tick their circles start to overlap**.
- On a collision, **each sprite starts the other sprite's script from the top**, the way a Scratch script always runs from its first block. So the swap is visible even if one sprite had already finished its own script.
- A pair that stays overlapping **doesn't swap again** until it separates and touches again. This avoids flip-flopping every frame.
- Your scripts are **never changed**. The UI shows `⇄ now running Cat 2's animation`, a ⇄ marker on each sprite card and a swap counter on the stage. Pressing Play again starts everyone on their own script.
- Works with any number of sprites and any scripts, not just the demo.

## Mobile

<img src="docs/mobile.jpg" alt="Phone layout" width="260" align="right">

Below 1024px wide the three columns stack: **stage and sprites → block palette (sideways-scrolling strip) → script**.
- On a palette block, swipe sideways to scroll the strip, or drag down to pull the block into the script.
- Delete buttons are always visible (no hover on touch), and touch targets are at least 24px.

Tested at 375, 768, 1024 and 1440px wide.

<br clear="right">

## Timing model
- Each **move / turn / go to** takes one beat of **0.1 s**, and the sprite slides smoothly between positions. So `repeat 3 { move 10 }` shows three distinct steps.
- **say / think** last their number of seconds.
- The engine runs **30 fixed ticks per second**, paced by real time. A slow device catches up instead of playing in slow motion.
- A `forever` loop with an empty body can't freeze the page: a loop whose body takes no time yields once per tick.

## Architecture

All state is plain immutable data. All logic is **pure functions**, so it's testable in Node with no browser. The impure parts (the clock and the DOM/pointer code) live only in `ui/`. This is the "functional core, imperative shell" pattern.

```
UI event ─► dispatch(action) ─► State.reducer (pure) ─► new state ─► React re-renders
                                     │
                 Script (edit block tree) · Engine (interpreter) · Hero (collisions)
```

```
src/
├── Main.res, index.css   entry point: mounts <App /> into index.html
├── core/                 pure logic: no React, no DOM
│   ├── Types.res         data model: block variant, sprite, state, running instructions
│   ├── Script.res        edits on the nested block tree: insert, remove, replace, move
│   ├── Engine.res        the interpreter: step(sprite, dt) -> sprite
│   ├── Hero.res          collision detection and animation swap
│   └── State.res         every action + the one reducer that applies them
├── ui/                   React components and browser glue
│   ├── App.res           owns state, the clock, the drag controller, page layout
│   ├── Palette.res       block palette
│   ├── BlockView.res     renders any block (recursive, for nested repeats)
│   ├── Stage.res         stage, sprites, speech/thought bubbles, sprite cards
│   └── Dnd.res           pointer-event drag and drop (mouse, touch, pen)
└── test/                 Node tests (npm test)
```

`ui/` depends on `core/`, never the other way round.

**Why ReScript:** a block is a **variant**, so every `switch` over blocks must handle every case. Adding a block makes the compiler point at every place that needs updating. There is no `null` (only `option`), and records are immutable by default.

## Tests
`npm test` runs assertion tests on the pure core:
- **Script edits**: insert, remove, replace, and move, including the index shift when moving within the same list
- **Interpreter**: beat timing, `repeat`, `forever`, bubbles, stage bounds, and empty loops that must not hang
- **Hero**: the brief's example (exactly one swap, then the sprites walk apart), replay, a bubble during a swap, live edits while running, sprite ids

The UI was also checked end to end in the browser on desktop (mouse) and phone size (touch).

## Notes
- **Starter project:** the brief links a Bitbucket starter repo and labels it "for demo visualization". This project was set up fresh with **Vite + ReScript 12 + React 19 + Tailwind 4**, because the starter is plain JavaScript and the brief prefers ReScript. It keeps the same layout and the same `npm i` / `npm start` / `localhost:3000` workflow. Happy to port it onto the starter repo if needed.
- **Only the blocks listed in the brief** are implemented, as instructed.
- **Sprite artwork** is an original SVG character, not Scratch's cat.
