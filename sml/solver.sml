(* solver.sml
   Breadth-first search, with no mutable data: the queue,
   the visited set, and the count are passed along as parameters, and
   each step calls the search again with their new versions.

   The moves come from the SAME pure tryMove the game uses. *)

(* The solver gives up after this many states (the same limit as Python). *)
val searchLimit = 200000

(* Canonical direction order: Up, Down, Left, Right. *)
val allDirections = [Up, Down, Left, Right]

(* The search loop. Its parameters ARE the search's whole state:

     current  : the state being expanded, and the path that reached it.
                The path is stored REVERSED (newest move first), because
                adding to the front of a list with :: is cheap. Paths
                share their older moves with their parent's path.
     dirs     : the directions still to try from current
     q        : the queue of (state, reversed path) waiting to be expanded
     visited  : every state seen so far
     count    : how many states are in visited

   When dirs runs out, take the next state from the queue and start
   over with all four directions. Every recursive call is a tail call,
   so this runs like a loop. *)
fun searchLoop (lvl : level, limit : int,
                current : state * direction list, dirs : direction list,
                q : (state * direction list) queue, visited : stateSet, count : int)
               : solveResult =
  case dirs of
      [] =>
        (case dequeue q of
             NONE => { path = NONE, explored = count }       (* every reachable state tried *)
           | SOME (next, rest) => searchLoop (lvl, limit, next, allDirections, rest, visited, count))
    | d :: more =>
        let
          val (s, revPath) = current
          (* The new state, unless the move is blocked or pushes a box
             into a dead corner (only the pushed box can have become stuck). *)
          val candidate =
            case tryMove (lvl, s, d) of
                Blocked => NONE
              | Moved s2 => SOME s2
              | Pushed s2 => if isDeadCorner (lvl, movedBoxPos (s, d)) then NONE else SOME s2
        in
          case candidate of
              NONE => searchLoop (lvl, limit, current, more, q, visited, count)
            | SOME s2 =>
                if setMember (s2, visited) then
                  searchLoop (lvl, limit, current, more, q, visited, count)
                else if count >= limit then
                  { path = NONE, explored = count }                  (* search limit reached *)
                else if isSolved (lvl, s2) then
                  (* Goal check on generation. Reverse the path once, here. *)
                  { path = SOME (List.rev (d :: revPath)), explored = count + 1 }
                else
                  searchLoop (lvl, limit, current, more,
                              enqueue ((s2, d :: revPath), q),
                              setInsert (s2, visited), count + 1)
        end

(* Find a shortest solution (in moves) from state start. *)
fun solve (lvl : level, start : state, limit : int) : solveResult =
  if isSolved (lvl, start) then { path = SOME [], explored = 1 }
  else if anyStuck (lvl, start) then { path = NONE, explored = 0 }
  else searchLoop (lvl, limit, (start, []), allDirections,
                   emptyQueue, setInsert (start, Leaf), 1)
