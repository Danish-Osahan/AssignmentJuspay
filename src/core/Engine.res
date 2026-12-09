// Engine.res — the interpreter. Pure: (sprite, dt) => sprite. No timers, no DOM.
//
// Timing rules:
//   - move / turn / go to take one `beat` (0.1 s), animated smoothly by the stage
//     -> `repeat 3 { move 10 }` shows 3 distinct steps over 0.3 s
//   - say / think wait N seconds, then hide the bubble
//   - every time-taking block holds the sprite for at least one tick, and a loop whose
//     body takes no time (e.g. forever { }) yields each iteration -> can't freeze the app
open Types

let fps = 30.
let tick = 1. /. fps // seconds per tick
let beat = 0.1 // seconds each motion block takes

// Keep sprites on the stage (Scratch "fences" them too).
let limitX = 240. -. 24.
let limitY = 180. -. 24.
let clamp = (v, lim) => Math.max(-.lim, Math.min(lim, v))

let rad = deg => deg *. Math.Constants.pi /. 180.

// Script -> fresh program.
let load = (script: script) => script->Array.map(b => Run(b))->List.fromArray

let isDone = sp => sp.program == list{}

// Does running these blocks take any time? (false = only empty loops inside)
let rec takesTime = blocks =>
  blocks->Array.some(b =>
    switch b {
    | Repeat(_, body) => takesTime(body)
    | _ => true
    }
  )

// Run one block's immediate effect.
let exec = (sp, block) =>
  switch block {
  // Scratch direction: 90 = right, 0 = up
  | Move(n) => {
      ...sp,
      x: clamp(sp.x +. n *. Math.sin(rad(sp.dir)), limitX),
      y: clamp(sp.y +. n *. Math.cos(rad(sp.dir)), limitY),
    }
  | Turn(d) => {...sp, dir: sp.dir +. d}
  | GoTo(x, y) => {...sp, x: clamp(x, limitX), y: clamp(y, limitY)}
  | Say(text, _) => {...sp, bubble: Some({kind: Speech, text})}
  | Think(text, _) => {...sp, bubble: Some({kind: Thought, text})}
  | Repeat(_) => sp // handled in `step`: it changes the program, not the sprite
  }

// Advance one sprite by one tick of `dt` seconds.
// Keeps executing instructions until one says "wait" (Wait / Yield) or the program ends.
let rec step = (sp, dt) =>
  switch sp.program {
  | list{} => sp

  | list{Yield, ...rest} => {...sp, program: rest}

  | list{Hide, ...rest} => step({...sp, bubble: None, program: rest}, dt)

  | list{Wait(t), ...rest} =>
    // tiny epsilon: 0.1 - 3 × (1/30) isn't exactly 0 in floating point
    t > dt +. 1e-9
      ? {...sp, program: list{Wait(t -. dt), ...rest}} // still waiting
      : step({...sp, program: rest}, 0.) // done: carry on this same tick

  | list{Loop(Some(0), _), ...rest} => step({...sp, program: rest}, dt) // finished loop

  | list{Loop(times, body), ...rest} =>
    // unroll ONE iteration, then the loop again with one fewer left.
    // Body takes no time (forever { })? Yield, or this would spin forever in one tick.
    let iteration = body->Array.map(b => Run(b))->List.fromArray
    let again = Loop(times->Option.map(n => n - 1), body)
    let next = takesTime(body) ? list{again, ...rest} : list{Yield, again, ...rest}
    step({...sp, program: List.concat(iteration, next)}, dt)

  | list{Run(Repeat(n, body)), ...rest} =>
    let times = n <= 0 ? None : Some(n) // 0 = forever
    step({...sp, program: list{Loop(times, body), ...rest}}, dt)

  // Time-taking blocks: do the effect now, then STOP this tick and wait.
  // (Returning instead of continuing means even "say for 0 seconds" takes a tick.)
  | list{Run((Say(_, secs) | Think(_, secs)) as b), ...rest} => {
      ...exec(sp, b),
      program: list{Wait(secs), Hide, ...rest},
    }

  | list{Run(b), ...rest} => {...exec(sp, b), program: list{Wait(beat), ...rest}}
  }
