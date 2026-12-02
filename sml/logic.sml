(* logic.sml
   The rules of the game, as pure functions. Nothing here changes
   anything: every function takes values and returns a new value.
   Because of that, the SAME tryMove is used both by the game (game.sml)
   and by the solver (solver.sml). *)

(* How far one step in direction d moves: (change in row, change in
   column). Row numbers grow downward, so Up is a row of ~1. *)
fun delta (d : direction) : pos =
  case d of
      Up => (~1, 0)          (* ~1 is how SML writes negative one *)
    | Down => (1, 0)
    | Left => (0, ~1)
    | Right => (0, 1)

(* The key that makes a move in direction d (used in hint messages). *)
fun directionKey (d : direction) : string =
  case d of Up => "w" | Down => "s" | Left => "a" | Right => "d"

(* The word for direction d (used in hint messages). *)
fun directionName (d : direction) : string =
  case d of Up => "up" | Down => "down" | Left => "left" | Right => "right"

(* The tile at a position. Anything outside the grid counts as a Wall.
   The bounds are checked FIRST, because List.nth raises the exception
   Subscript for an index that is out of range. *)
fun tileAt (lvl : level, (r, c) : pos) : tile =
  if r < 0 orelse r >= #height lvl orelse c < 0 orelse c >= #width lvl then Wall
  else List.nth (List.nth (#grid lvl, r), c)

(* Small questions about one square, built on tileAt and the state. *)
fun isWall (lvl : level, p : pos) : bool = tileAt (lvl, p) = Wall

fun isTarget (lvl : level, p : pos) : bool = tileAt (lvl, p) = Target

fun hasBox (s : state, p : pos) : bool = List.exists (fn b => b = p) (#boxes s)

(* Try one step in direction d. This is the heart of the program.

   The case looks at the square ahead: what tile it is, and whether a
   box is on it. If there is a box, a second case looks one square
   further. The compiler checks that every combination is covered. *)
fun tryMove (lvl : level, s : state, d : direction) : moveResult =
  let
    val ahead = addPos (#player s, delta d)
    val beyond = addPos (ahead, delta d)
  in
    case (tileAt (lvl, ahead), hasBox (s, ahead)) of
        (Wall, _) => Blocked                              (* walking into a wall *)
      | (_, false) => Moved { player = ahead, boxes = #boxes s }
      | (_, true) =>                                      (* a box: can it be pushed? *)
          (case (tileAt (lvl, beyond), hasBox (s, beyond)) of
               (Wall, _) => Blocked                       (* wall behind the box *)
             | (_, true) => Blocked                       (* another box behind it *)
             | (_, false) =>
                 (* Move the box: take it out of the list and insert it at
                    its new square, so the list stays sorted. *)
                 Pushed { player = ahead,
                          boxes = insertPos (beyond, removePos (ahead, #boxes s)) })
  end

(* Where a box pushed from state s in direction d ends up:
   two squares from the player's position BEFORE the push. *)
fun movedBoxPos (s : state, d : direction) : pos =
  addPos (addPos (#player s, delta d), delta d)

(* Solved when every box is on a target. *)
fun isSolved (lvl : level, s : state) : bool =
  List.all (fn b => isTarget (lvl, b)) (#boxes s)

(* A box is stuck if: not a target, a wall above or below, AND a wall left or right. *)
fun isDeadCorner (lvl : level, (r, c) : pos) : bool =
  not (isTarget (lvl, (r, c)))
  andalso (isWall (lvl, (r - 1, c)) orelse isWall (lvl, (r + 1, c)))
  andalso (isWall (lvl, (r, c - 1)) orelse isWall (lvl, (r, c + 1)))

(* True if at least one box is stuck in a dead corner. Used for the
   game's warning and by the solver's first check. *)
fun anyStuck (lvl : level, s : state) : bool =
  List.exists (fn b => isDeadCorner (lvl, b)) (#boxes s)
