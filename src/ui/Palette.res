// Palette.res — block palette. Drag a block into the script (or tap/click to append).
// Dragging a script block back here deletes it, like Scratch.
// Desktop: left column. Phone: a sideways-scrolling strip.
open Types

let groups = [
  ("Motion", "bg-[#4C97FF]", [Move(10.), Turn(15.), GoTo(0., 0.)]),
  ("Looks", "bg-[#9966FF]", [Say("Hello!", 2.), Think("Hmm...", 2.)]),
  ("Control", "bg-[#FFAB19]", [Repeat(10, [])]),
]

@react.component
let make = (~startDrag: Dnd.drag => unit, ~deleting: bool) =>
  <aside
    id="palette"
    className={"relative flex w-full shrink-0 gap-5 overflow-x-auto border-b p-4 transition lg:w-80 lg:flex-col lg:overflow-y-auto lg:border-b-0 lg:border-r " ++ (
      deleting ? "border-red-200 bg-red-50" : "border-slate-200 bg-white"
    )}>
    {deleting
      ? <div className="pointer-events-none absolute inset-0 z-10 flex items-center justify-center text-sm font-semibold text-red-400">
          {React.string("Drop here to delete")}
        </div>
      : React.null}
    {groups
    ->Array.map(((title, dot, blocks)) =>
      <section key=title className="flex shrink-0 flex-col gap-2">
        <h2 className="flex items-center gap-2 text-xs font-semibold uppercase tracking-wide text-slate-500">
          <span className={"h-3 w-3 rounded-full " ++ dot} />
          {React.string(title)}
        </h2>
        {blocks
        ->Array.mapWithIndex((b, i) =>
          <div
            key={Int.toString(i)}
            // pan-x: on a phone, swiping sideways still scrolls this strip;
            // dragging down pulls the block out into the script
            className={"w-fit cursor-grab touch-pan-x select-none transition hover:brightness-110 active:scale-95 " ++ (
              deleting ? "opacity-30" : ""
            )}
            onPointerDown={e => Dnd.press(e, ~source=FromPalette(b), ~block=b, ~start=startDrag)}>
            {BlockView.render(b, ~h=None, ~parent=list{}, ~index=i)}
          </div>
        )
        ->React.array}
      </section>
    )
    ->React.array}
  </aside>
