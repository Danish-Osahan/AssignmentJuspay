// Dnd.res — drag & drop with POINTER events: one code path for mouse, touch and pen.
// (Native HTML5 drag events don't fire for touch on phones.)
//
// How it works:
//   pointerdown on a block -> remember it (not dragging yet)
//   moved > 5px            -> dragging: a "ghost" copy follows the finger/cursor
//   pointerup              -> find what is under the pointer and drop there
//   barely moved           -> it was a tap/click (palette: append the block)
//
// Drop zones are found with document.elementFromPoint, because on touch screens
// the browser sends every move to the element where the touch STARTED.
// DOM ids say what things are:
//   "list:0.2"    a list of blocks: "list:" = the script, "list:0.2" = body of the Repeat at path 0.2
//   "slot:0.2:1"  the block at index 1 of that list
//   "palette"     the palette -> delete the dragged block
// The insertion index is decided by GEOMETRY (how many blocks of the list have their
// middle above the pointer), so it stays stable when the blue line pushes blocks down
// or the pointer sits in a gap / to the right of a short block.

// What is being dragged.
type source =
  | FromPalette(Types.block) // a new copy
  | FromScript(Script.parent, int) // an existing block (with everything inside it)

// Where it would land: insert at (parent list, index).
type spot = (Script.parent, int)

type target = Spot(spot) | Palette | Nowhere

type drag = {
  source: source,
  block: Types.block, // drawn by the ghost
  startX: float,
  startY: float,
  x: float, // pointer now
  y: float,
  offX: float, // where inside the block it was grabbed, so the ghost doesn't jump
  offY: float,
  active: bool, // moved past the threshold (false = still could be a click)
}

let threshold = 5. // px before a press becomes a drag

// --- browser bindings: tell ReScript the types of these JS APIs ---
type rect = {left: float, top: float, height: float}
@send external rect: Dom.element => rect = "getBoundingClientRect"
@send @return(nullable) external closest: (Dom.element, string) => option<Dom.element> = "closest"
@val @scope("document") @return(nullable)
external elementFromPoint: (float, float) => option<Dom.element> = "elementFromPoint"
@get external id: Dom.element => string = "id"
@val @scope("document") @return(nullable) external byId: string => option<Dom.element> = "getElementById"
@get external pointerTarget: ReactEvent.Pointer.t => Dom.element = "target"
@get external currentTarget: ReactEvent.Pointer.t => Dom.element = "currentTarget"

// window-level pointer events (moves keep coming even outside the block)
type pointer = {clientX: float, clientY: float}
@val @scope("window") external listen: (string, pointer => unit) => unit = "addEventListener"
@val @scope("window") external unlisten: (string, pointer => unit) => unit = "removeEventListener"

// --- encoding a location into a DOM id and back ---
let pathToString = parent => parent->List.toArray->Array.map(i => Int.toString(i))->Array.join(".")
let pathOfString = s =>
  s == "" ? list{} : s->String.split(".")->Array.filterMap(s => Int.fromString(s))->List.fromArray

let listId = parent => "list:" ++ pathToString(parent)
let slotId = (parent, index) => `slot:${pathToString(parent)}:${Int.toString(index)}`

// What is under the pointer? The innermost list wins (closest() walks up from the element).
let targetAt = (x, y) =>
  switch elementFromPoint(x, y)->Option.flatMap(el => el->closest(`[id^="list:"],#palette`)) {
  | None => Nowhere
  | Some(el) if el->id == "palette" => Palette
  | Some(el) =>
    let path = el->id->String.slice(~start=5)
    let middle = s => {
      let r = rect(s)
      r.top +. r.height /. 2.
    }
    // insertion index = how many blocks of this list have their middle above the pointer
    let rec count = i =>
      switch byId(`slot:${path}:${Int.toString(i)}`) {
      | Some(s) if middle(s) < y => count(i + 1)
      | _ => i
      }
    Spot((pathOfString(path), count(0)))
  }

// onPointerDown for any draggable block.
let press = (e, ~source, ~block, ~start: drag => unit) => {
  let onControl = e->pointerTarget->closest("input,button")->Option.isSome
  if ReactEvent.Pointer.button(e) == 0 && !onControl {
    ReactEvent.Pointer.stopPropagation(e) // a block inside a Repeat drags itself, not the Repeat
    ReactEvent.Pointer.preventDefault(e) // no text selection while dragging
    let x = ReactEvent.Pointer.clientX(e)->Int.toFloat
    let y = ReactEvent.Pointer.clientY(e)->Int.toFloat
    let r = e->currentTarget->rect
    start({source, block, startX: x, startY: y, x, y, offX: x -. r.left, offY: y -. r.top, active: false})
  }
}

// Auto-scroll while dragging near the top/bottom edge of the screen, so blocks that are
// off-screen (long scripts, or the script below the palette on a phone) can be reached.
@val @scope("window") external innerHeight: float = "innerHeight"
@val @scope("window") external scrollWindow: (float, float) => unit = "scrollBy"
@val @scope("document") @return(nullable)
external query: string => option<Dom.element> = "querySelector"
@send external scrollBy: (Dom.element, float, float) => unit = "scrollBy"
let edge = 70.
// returns true if it scrolled (then the drop target under the pointer may have changed)
let autoScroll = y => {
  let dy = y < edge ? -12. : y > innerHeight -. edge ? 12. : 0.
  if dy != 0. {
    scrollWindow(0., dy) // phone: the whole page scrolls
    query("main > section")->Option.forEach(s => s->scrollBy(0., dy)) // desktop: script panel
  }
  dy != 0.
}
