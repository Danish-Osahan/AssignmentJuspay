// Script.res — pure helpers to edit a script (a tree of blocks).
// Every function returns a NEW script; the input is never changed.
//
// A block's location = (parent, index):
//   parent = path to the list it lives in
//     list{}     -> top-level script
//     list{2}    -> body of the Repeat at top-level index 2
//     list{2, 0} -> body of the Repeat at index 0 inside that one
//   index = position inside that list
open Types

type parent = list<int>

let insertAt = (arr, i, x) => [...arr->Array.slice(~start=0, ~end=i), x, ...arr->Array.slice(~start=i)]

// Find the list named by `parent`, apply `f` to it, rebuild the tree around the result.
let rec onList = (blocks: script, parent: parent, f: script => script): script =>
  switch parent {
  | list{} => f(blocks)
  | list{i, ...rest} =>
    blocks->Array.mapWithIndex((b, j) =>
      switch b {
      | Repeat(n, body) if j == i => Repeat(n, onList(body, rest, f))
      | _ => b // not on the path: keep as is
      }
    )
  }

let append = (script, block) => [...script, block]

let insert = (script, ~parent, ~index, block) =>
  onList(script, parent, l => insertAt(l, index, block))

let remove = (script, ~parent, ~index) =>
  onList(script, parent, l => l->Array.filterWithIndex((_, j) => j != index))

let replace = (script, ~parent, ~index, block) =>
  onList(script, parent, l => l->Array.mapWithIndex((b, j) => j == index ? block : b))

// ---------- Moving blocks (drag & drop) ----------

// Block at (parent, index), if any.
let rec get = (blocks: script, parent: parent, index) =>
  switch parent {
  | list{} => blocks[index]
  | list{i, ...rest} =>
    switch blocks[i] {
    | Some(Repeat(_, body)) => get(body, rest, index)
    | _ => None
    }
  }

let rec startsWith = (l, prefix) =>
  switch (l, prefix) {
  | (_, list{}) => true
  | (list{a, ...r}, list{b, ...p}) => a == b && startsWith(r, p)
  | _ => false
  }

// Removing the block at (parent, index) shifts its later siblings left by one.
// Fix up a full path (e.g. a drop target) that runs through that list.
let rec shift = (path, parent, index) =>
  switch (path, parent) {
  | (list{k, ...rest}, list{}) => list{k > index ? k - 1 : k, ...rest}
  | (list{a, ...r}, list{b, ...p}) if a == b => list{a, ...shift(r, p, index)}
  | _ => path
  }

// list{2, 0, 3} -> (list{2, 0}, 3)
let splitLast = path => {
  let rev = List.reverse(path)
  switch rev {
  | list{last, ...init} => (List.reverse(init), last)
  | list{} => (list{}, 0)
  }
}

// Move block from (fp, fi) to insertion point (tp, ti).
// Dropping a Repeat inside its own body is ignored.
let move = (script, ~from as (fp, fi), ~to_ as (tp, ti)) => {
  let self = List.concat(fp, list{fi})
  switch get(script, fp, fi) {
  | Some(b) if !startsWith(tp, self) =>
    let (p, i) = splitLast(shift(List.concat(tp, list{ti}), fp, fi))
    script->remove(~parent=fp, ~index=fi)->insert(~parent=p, ~index=i, b)
  | _ => script
  }
}
