// App.res — owns the ONE state (via useReducer) and passes data + callbacks down.
// Components never change state themselves: they `dispatch` an action.
open Types

@react.component
let make = () => {
  let (state, dispatch) = React.useReducer(State.reducer, State.init)
  let selected = state.sprites->Array.find(sp => sp.id == state.selectedId)

  // The clock: while running, send fixed 1/30 s Ticks that keep pace with REAL time.
  // A slow phone may call the timer late (e.g. every 50 ms): we then send 1-2 Ticks to
  // catch up, so animations run at the same speed everywhere instead of in slow motion.
  // This is the ONLY impure part of the engine; Engine.step itself is pure.
  React.useEffect1(() =>
    if state.running {
      let last = ref(Date.now())
      let owed = ref(0.) // seconds of simulation not yet run
      let id = setInterval(() => {
        let now = Date.now()
        // cap: a tab that slept for minutes shouldn't fast-forward through everything
        owed := owed.contents +. Math.min(now -. last.contents, 250.) /. 1000.
        last := now
        while owed.contents >= Engine.tick {
          dispatch(Tick(Engine.tick))
          owed := owed.contents -. Engine.tick
        }
      }, Float.toInt(Engine.tick *. 1000.))
      Some(() => clearInterval(id)) // cleanup when Stop / finished
    } else {
      None
    }
  , [state.running])

  // Drag state is short-lived UI state, so it lives here, not in the reducer.
  // The reducer only hears the final result (InsertBlock / MoveBlock / RemoveBlock).
  let (drag, setDrag) = React.useState((): option<Dnd.drag> => None)
  let (over, setOver) = React.useState((): option<Dnd.spot> => None)

  // While a block is pressed, follow the pointer at window level (works outside the block,
  // and for touch, where every move is sent to the element the finger started on).
  React.useEffect1(() =>
    switch drag {
    | None => None
    | Some(d) =>
      let move = ({clientX: x, clientY: y}: Dnd.pointer) => {
        let active = d.active || Math.hypot(x -. d.startX, y -. d.startY) > Dnd.threshold
        setDrag(_ => Some({...d, x, y, active}))
        let spot = switch (active, Dnd.targetAt(x, y)) {
        | (true, Spot(s)) => Some(s)
        | _ => None
        }
        setOver(prev => prev == spot ? prev : spot) // re-render only when the line moves
      }
      let up = ({clientX: x, clientY: y}: Dnd.pointer) => {
        switch (d.active, d.source, Dnd.targetAt(x, y)) {
        | (false, FromPalette(b), _) => dispatch(AddBlock(b)) // a tap/click: append
        | (true, FromPalette(b), Spot((p, i))) => dispatch(InsertBlock(p, i, b))
        | (true, FromScript(fp, fi), Spot(spot)) => dispatch(MoveBlock((fp, fi), spot))
        | (true, FromScript(fp, fi), Palette) => dispatch(RemoveBlock(fp, fi))
        | _ => () // dropped nowhere useful / tapped a script block: nothing
        }
        setDrag(_ => None)
        setOver(_ => None)
      }
      let cancel = _ => {
        setDrag(_ => None)
        setOver(_ => None)
      }
      Dnd.listen("pointermove", move)
      Dnd.listen("pointerup", up)
      Dnd.listen("pointercancel", cancel)
      // keep scrolling while the finger rests near an edge (no pointermove fires then)
      let scroller = setInterval(() =>
        if d.active && Dnd.autoScroll(d.y) {
          let spot = switch Dnd.targetAt(d.x, d.y) {
          | Spot(s) => Some(s)
          | _ => None
          }
          setOver(prev => prev == spot ? prev : spot)
        }
      , 16)
      Some(
        () => {
          clearInterval(scroller)
          Dnd.unlisten("pointermove", move)
          Dnd.unlisten("pointerup", up)
          Dnd.unlisten("pointercancel", cancel)
        },
      )
    }
  , [drag])

  let startDrag = d => setDrag(_ => Some(d))
  let activeDrag = switch drag {
  | Some({active: true} as d) => Some(d)
  | _ => None
  }
  let handlers: BlockView.handlers = {
    update: (parent, index, b) => dispatch(UpdateBlock(parent, index, b)),
    remove: (parent, index) => dispatch(RemoveBlock(parent, index)),
    startDrag,
    over,
    dragging: switch activeDrag {
    | Some({source: FromScript(p, i)}) => Some((p, i))
    | _ => None
    },
  }
  let deleting = switch activeDrag {
  | Some({source: FromScript(_)}) => true
  | _ => false
  }

  let headerBtn = active =>
    "whitespace-nowrap rounded-lg px-2 py-1.5 text-xs font-semibold transition sm:px-3 sm:text-sm " ++ (
      active ? "bg-white text-[#855CD6]" : "bg-white/15 hover:bg-white/25"
    )

  // Phone: one scrolling page (stage, palette strip, script). md+ : three fixed columns.
  <div className="flex min-h-screen flex-col lg:h-screen">
    <header
      className="sticky top-0 z-20 flex flex-wrap items-center gap-2 bg-[#855CD6] px-3 py-2 text-white shadow sm:gap-4 sm:px-5 sm:py-3">
      <h1 className="text-base font-bold tracking-tight sm:text-lg">
        {React.string("Scratch")}
        <span className="hidden sm:inline"> {React.string(" · ReScript")} </span>
      </h1>
      <div className="ml-auto flex gap-1.5 sm:gap-2">
        <button
          className={headerBtn(false)}
          title="Two cats walk into each other and swap animations"
          onClick={_ => dispatch(LoadDemo)}>
          {React.string("⇄ Hero demo")}
        </button>
        <button className={headerBtn(state.running)} onClick={_ => dispatch(Play)}>
          {React.string(state.running ? "● Running" : "▶ Play")}
        </button>
        <button className={headerBtn(false)} onClick={_ => dispatch(Stop)}>
          {React.string("■ Stop")}
        </button>
        <button
          className={headerBtn(false)}
          title="Stop and put sprites back where they were when Play was pressed"
          onClick={_ => dispatch(Reset)}>
          {React.string("↺ Reset")}
        </button>
      </div>
    </header>
    <main className="flex flex-1 flex-col lg:min-h-0 lg:flex-row">
      <Palette startDrag deleting />
      <section
        // bare background = append at the end of the top-level script
        id={Dnd.listId(list{})}
        className="min-h-72 flex-1 overflow-auto bg-[radial-gradient(#cbd5e1_1px,transparent_1px)] [background-size:16px_16px] p-4 sm:p-6 lg:min-h-0">
        <h2 className="mb-3 text-xs font-semibold uppercase tracking-wide text-slate-500">
          {React.string(
            switch selected {
            | Some(sp) => sp.name ++ " · script"
            | None => "No sprite selected"
            },
          )}
          // hero swap: tell the user this sprite is running someone else's script
          {switch selected {
          | Some(sp) if sp.playing != sp.id =>
            let owner =
              state.sprites
              ->Array.find(o => o.id == sp.playing)
              ->Option.mapOr("another sprite", o => o.name)
            <span className="ml-2 rounded-full bg-amber-100 px-2 py-0.5 normal-case tracking-normal text-amber-700">
              {React.string(`⇄ now running ${owner}'s animation`)}
            </span>
          | _ => React.null
          }}
        </h2>
        <div className="flex flex-col gap-1">
          {switch selected {
          | Some({script: []}) =>
            <p className="text-sm text-slate-400">
              {React.string("Drag a block here (or tap it) to start.")}
            </p>
          | Some(sp) => BlockView.list(sp.script, ~h=Some(handlers), ~parent=list{})
          | None => React.null
          }}
        </div>
      </section>
      // stage: top of the page on phones, right column (scaling with the window) on md+
      <aside
        className="order-first w-full shrink-0 border-b border-slate-200 bg-slate-50 p-3 sm:p-4 lg:order-none lg:w-[clamp(280px,36vw,520px)] lg:overflow-y-auto lg:border-b-0 lg:border-l">
        <Stage
          sprites=state.sprites
          selectedId=state.selectedId
          swaps=state.swaps
          onSelect={id => dispatch(SelectSprite(id))}
          onAddSprite={() => dispatch(AddSprite)}
          onDelete={id => dispatch(DeleteSprite(id))}
        />
      </aside>
    </main>
    // the "ghost": a copy of the dragged block following the pointer.
    // pointer-events-none so elementFromPoint sees what is UNDER it.
    {switch activeDrag {
    | Some(d) =>
      let px = f => Float.toString(f) ++ "px"
      <div
        className="pointer-events-none fixed z-50 rotate-2 opacity-90 drop-shadow-xl"
        style={{left: px(d.x -. d.offX), top: px(d.y -. d.offY)}}>
        {BlockView.render(d.block, ~h=None, ~parent=list{}, ~index=0)}
      </div>
    | None => React.null
    }}
  </div>
}
