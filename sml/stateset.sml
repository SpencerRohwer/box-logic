(* stateset.sml
   The solver's set of visited states, as an (unbalanced) binary search
   tree. Python uses its built-in set instead; SML's Basis Library has
   no set we are allowed to use, so we write one.

   A search tree needs a way to put states in ORDER, so we define a
   comparison that returns LESS, EQUAL, or GREATER. *)

(* Compare two sorted box lists, position by position (like comparing
   words letter by letter). All states of one level have the same
   number of boxes, but shorter-first is handled anyway. *)
fun compareBoxes (a : pos list, b : pos list) : order =
  case (a, b) of
      ([], []) => EQUAL
    | ([], _) => LESS
    | (_, []) => GREATER
    | (x :: xs, y :: ys) =>
        (case comparePos (x, y) of
             EQUAL => compareBoxes (xs, ys)
           | other => other)

(* Player position first; if the players are equal, compare the boxes. *)
fun compareState (s1 : state, s2 : state) : order =
  case comparePos (#player s1, #player s2) of
      EQUAL => compareBoxes (#boxes s1, #boxes s2)
    | other => other

(* Walk down the tree: go left if smaller, right if larger. *)
fun setMember (s : state, t : stateSet) : bool =
  case t of
      Leaf => false
    | Node (left, x, right) =>
        (case compareState (s, x) of
             LESS => setMember (s, left)
           | GREATER => setMember (s, right)
           | EQUAL => true)

(* Insert by building a NEW path from the root down to the new leaf.
   Only the nodes on that path are new; every subtree we did not walk
   into is shared, unchanged, between the old tree and the new one. *)
fun setInsert (s : state, t : stateSet) : stateSet =
  case t of
      Leaf => Node (Leaf, s, Leaf)
    | Node (left, x, right) =>
        (case compareState (s, x) of
             LESS => Node (setInsert (s, left), x, right)
           | GREATER => Node (left, x, setInsert (s, right))
           | EQUAL => t)                       (* already there *)
