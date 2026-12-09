// Stage.res — right column: the 480x360 stage and the sprite list.
open Types

// Scratch stage size. Origin (0,0) is the centre, y grows upward.
let width = 480.
let height = 360.
let size = 64. // sprite box in px

// Each sprite gets its own colour (derived from its id) so you can tell them apart.
let hue = id => {
  let n = id->String.slice(~start=1)->Int.fromString->Option.getOr(1)
  mod((n - 1) * 67, 360)
}

// Original little character. Eyes sit on the right so "facing" is visible.
module Critter = {
  @react.component
  let make = (~hue: int) =>
    <svg
      viewBox="0 0 64 64"
      className="h-full w-full drop-shadow"
      style={{filter: `hue-rotate(${Int.toString(hue)}deg)`}}>
      <ellipse cx="32" cy="36" rx="24" ry="20" fill="#FF8C42" />
      <polygon points="14,22 20,6 28,18" fill="#FF8C42" />
      <polygon points="36,18 44,6 50,22" fill="#FF8C42" />
      <circle cx="40" cy="32" r="5" fill="white" />
      <circle cx="42" cy="32" r="2.5" fill="#1e293b" />
      <circle cx="24" cy="32" r="5" fill="white" />
      <circle cx="26" cy="32" r="2.5" fill="#1e293b" />
      <path d="M 28 44 Q 33 48 38 44" stroke="#1e293b" strokeWidth="2" fill="none" />
    </svg>
}

module Bubble = {
  @react.component
  let make = (~bubble, ~place) => {
    let shape = switch bubble.kind {
    | Speech => "rounded-2xl"
    | Thought => "rounded-full italic"
    }
    <div
      className={"absolute z-10 w-max max-w-40 break-words border border-slate-300 bg-white px-3 py-1 text-xs text-slate-700 shadow " ++
      place ++
      " " ++
      shape}>
      {React.string(bubble.text)}
    </div>
  }
}

module SpriteView = {
  @react.component
  let make = (~sprite) => {
    // Scratch coords -> % of stage from top-left (stage scales with the window)
    let left = (width /. 2. +. sprite.x -. size /. 2.) /. width *. 100.
    let top = (height /. 2. -. sprite.y -. size /. 2.) /. height *. 100.
    let pct = f => Float.toString(f) ++ "%"
    // keep the bubble inside the stage: flip left near the right edge, below near the top
    let place =
      (sprite.x > 60. ? "right-1/2" : "left-1/2") ++ (sprite.y > 100. ? " top-full mt-1" : " bottom-full mb-1")
    <div
      className="absolute"
      // short CSS transition smooths the jump between ticks
      style={{
        left: pct(left),
        top: pct(top),
        width: pct(size /. width *. 100.),
        height: pct(size /. height *. 100.),
        transition: "left 100ms linear, top 100ms linear", // = Engine.beat
      }}>
      // only the body rotates; the bubble stays upright
      <div
        style={{
          transform: `rotate(${Float.toString(sprite.dir -. 90.)}deg)`,
          transition: "transform 100ms linear",
        }}>
        <Critter hue={hue(sprite.id)} />
      </div>
      {switch sprite.bubble {
      | Some(b) => <Bubble bubble=b place />
      | None => React.null
      }}
    </div>
  }
}

let round = f => Float.toString(Math.round(f))

@react.component
let make = (~sprites, ~selectedId, ~swaps, ~onSelect, ~onAddSprite, ~onDelete) => {
  let selected = sprites->Array.find(sp => sp.id == selectedId)
  <div className="flex flex-col gap-3">
    <div className="relative mx-auto aspect-[4/3] w-full max-w-md overflow-hidden lg:max-w-none rounded-xl border border-slate-200 bg-white shadow-sm">
      {sprites->Array.map(sp => <SpriteView key=sp.id sprite=sp />)->React.array}
      // hero feature feedback: how many collision swaps so far
      {swaps > 0
        ? <div
            className="absolute left-2 top-2 rounded-full bg-amber-100 px-3 py-1 text-xs font-semibold text-amber-700 shadow-sm">
            {React.string(`⇄ ${Int.toString(swaps)} collision swap${swaps == 1 ? "" : "s"}`)}
          </div>
        : React.null}
    </div>
    <div className="rounded-xl border border-slate-200 bg-white p-3 shadow-sm">
      <div className="mb-2 flex items-baseline justify-between">
        <h2 className="text-xs font-semibold uppercase tracking-wide text-slate-500">
          {React.string("Sprites")}
        </h2>
        // live position of the selected sprite, like Scratch's sprite info
        {switch selected {
        | Some(sp) =>
          <span className="font-mono text-xs text-slate-500">
            {React.string(`x ${round(sp.x)}  y ${round(sp.y)}  dir ${round(sp.dir)}`)}
          </span>
        | None => React.null
        }}
      </div>
      <div className="flex flex-wrap gap-2">
        {sprites
        ->Array.map(sp =>
          <div key=sp.id className="group relative">
            <button
              onClick={_ => onSelect(sp.id)}
              className={"flex w-20 flex-col items-center rounded-lg border-2 p-2 text-xs transition " ++ (
                sp.id == selectedId ? "border-[#4C97FF] bg-blue-50" : "border-slate-200 hover:border-slate-300"
              )}>
              <div className="h-10 w-10"> <Critter hue={hue(sp.id)} /> </div>
              {React.string(sp.name)}
            </button>
            {sp.playing != sp.id
              ? <span
                  title="Running another sprite's animation (hero swap)"
                  className="absolute -left-1.5 -top-1.5 rounded-full bg-amber-400 px-1.5 text-[10px] font-bold text-white shadow">
                  {React.string("⇄")}
                </span>
              : React.null}
            {Array.length(sprites) > 1
              ? <button
                  title={"Delete " ++ sp.name}
                  onClick={_ => onDelete(sp.id)}
                  className="absolute -right-2 -top-2 h-6 w-6 rounded-full md:-right-1.5 md:-top-1.5 md:h-5 md:w-5 bg-slate-700 text-xs leading-none text-white shadow hover:bg-red-500 md:hidden md:group-hover:block">
                  {React.string("×")}
                </button>
              : React.null}
          </div>
        )
        ->React.array}
        <button
          onClick={_ => onAddSprite()}
          className="flex w-20 flex-col items-center justify-center rounded-lg border-2 border-dashed border-slate-300 p-2 text-xs text-slate-500 transition hover:border-[#4C97FF] hover:text-[#4C97FF]">
          <span className="text-2xl leading-10"> {React.string("+")} </span>
          {React.string("Add sprite")}
        </button>
      </div>
    </div>
  </div>
}
