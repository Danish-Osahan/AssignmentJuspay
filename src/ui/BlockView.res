// BlockView.res — turns a `block` value into JSX.
// Palette: handlers = None (read-only). Script area: handlers = Some(...) (editable).
open Types

type handlers = {
  update: (Script.parent, int, block) => unit,
  remove: (Script.parent, int) => unit,
  // drag & drop
  startDrag: Dnd.drag => unit, // pointer pressed on a block
  over: option<Dnd.spot>, // current insertion point (draws the blue line)
  dragging: option<Dnd.spot>, // block being dragged right now (drawn faded)
}

let colors = block =>
  switch category(block) {
  | Motion => "bg-[#4C97FF] border-[#3373CC]"
  | Looks => "bg-[#9966FF] border-[#774DCB]"
  | Control => "bg-[#FFAB19] border-[#CF8B17]"
  }

let pill = "rounded-full bg-white px-2 py-0.5 text-center text-xs text-slate-700 outline-none focus:ring-2 focus:ring-white/60"
let s = React.string

// Number input keeps its own text so half-typed values like "-" or "1." are allowed;
// it only reports upward when the text parses to a number.
module NumInput = {
  @react.component
  let make = (~value: float, ~onChange: option<float => unit>) => {
    let (text, setText) = React.useState(() => Float.toString(value))
    // value changed from outside (e.g. scripts swapped): resync text
    React.useEffect1(() => {
      if Float.fromString(text) != Some(value) {
        setText(_ => Float.toString(value))
      }
      None
    }, [value])
    <input
      className={pill ++ " w-12"}
      value=text
      readOnly={Option.isNone(onChange)}
      onChange={e => {
        let t = ReactEvent.Form.target(e)["value"]
        setText(_ => t)
        switch (onChange, Float.fromString(t)) {
        | (Some(f), Some(v)) => f(v)
        | _ => ()
        }
      }}
    />
  }
}

module TextInput = {
  @react.component
  let make = (~value: string, ~onChange: option<string => unit>) =>
    <input
      className={pill ++ " w-20"}
      value
      readOnly={Option.isNone(onChange)}
      onChange={e =>
        switch onChange {
        | Some(f) => f(ReactEvent.Form.target(e)["value"])
        | None => ()
        }}
    />
}

let rec render = (block, ~h: option<handlers>, ~parent: Script.parent, ~index: int) => {
  // `on(mk)`: given how to rebuild this block from a new input value,
  // produce the input's onChange (or None when read-only).
  let on = mk => h->Option.map(h => v => h.update(parent, index, mk(v)))
  let num = (v, mk) => <NumInput value=v onChange={on(mk)} />
  let txt = (v, mk) => <TextInput value=v onChange={on(mk)} />

  let row = switch block {
  | Move(n) => <> {s("move")} {num(n, v => Move(v))} {s("steps")} </>
  | Turn(d) => <> {s("turn ↻")} {num(d, v => Turn(v))} {s("degrees")} </>
  | GoTo(x, y) => <> {s("go to x:")} {num(x, v => GoTo(v, y))} {s("y:")} {num(y, v => GoTo(x, v))} </>
  | Say(t, sec) => <> {s("say")} {txt(t, v => Say(v, sec))} {s("for")} {num(sec, v => Say(t, v))} {s("seconds")} </>
  | Think(t, sec) =>
    <> {s("think")} {txt(t, v => Think(v, sec))} {s("for")} {num(sec, v => Think(t, v))} {s("seconds")} </>
  | Repeat(n, body) =>
    <>
      {s("repeat")}
      {num(Int.toFloat(n), v => Repeat(Math.Int.max(0, Float.toInt(v)), body))}
      {s(n == 0 ? "forever" : "times")}
    </>
  }

  let close = switch h {
  | Some(h) =>
    <button
      title="Remove block"
      className="ml-auto h-6 w-6 shrink-0 md:h-5 md:w-5 rounded-full bg-black/20 text-xs leading-none hover:bg-black/40 md:hidden md:group-hover:block"
      onClick={_ => h.remove(parent, index)}>
      {s("×")}
    </button>
  | None => React.null
  }

  let header = "group flex items-center gap-2 px-3 py-2 text-sm font-medium text-white"
  switch block {
  | Repeat(_, body) =>
    <div className={"w-fit min-w-48 rounded-lg border-b-2 shadow-sm " ++ colors(block)}>
      <div className=header> row close </div>
      // the "C" mouth where nested blocks live.
      // Hovering its empty part = insert at the end of the body.
      {
        let inner = List.concat(parent, list{index})
        <div
          id=?{h->Option.map(_ => Dnd.listId(inner))}
          className="ml-4 flex min-h-8 flex-col gap-1 rounded-l-md bg-slate-100 p-1">
          {list(body, ~h, ~parent=inner)}
        </div>
      }
      <div className="h-4" />
    </div>
  | _ => <div className={"w-fit rounded-lg border-b-2 shadow-sm " ++ header ++ " " ++ colors(block)}> row close </div>
  }
}

and list = (blocks, ~h, ~parent) => {
  // blue insertion line, shown where the dragged block would land
  let line = i =>
    switch h {
    | Some({over: Some((p, j))}) if p == parent && j == i =>
      <div className="my-0.5 h-1 w-40 rounded-full bg-sky-500 shadow-[0_0_6px] shadow-sky-400" />
    | _ => React.null
    }
  <>
    {blocks
    ->Array.mapWithIndex((b, i) =>
      <React.Fragment key={Int.toString(i)}>
        {line(i)}
        {switch h {
        | Some(h) =>
          <div
            id={Dnd.slotId(parent, i)}
            // touch-none: a finger on a block drags it instead of scrolling the page
            className={"w-fit cursor-grab touch-none select-none active:cursor-grabbing " ++ (
              h.dragging == Some((parent, i)) ? "opacity-40" : ""
            )}
            onPointerDown={e => Dnd.press(e, ~source=FromScript(parent, i), ~block=b, ~start=h.startDrag)}>
            {render(b, ~h=Some(h), ~parent, ~index=i)}
          </div>
        | None => <div> {render(b, ~h, ~parent, ~index=i)} </div>
        }}
      </React.Fragment>
    )
    ->React.array}
    {line(Array.length(blocks))}
  </>
}
