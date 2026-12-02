(* types.sml
   Every type and datatype used by the program, in one place.

   Two kinds of declarations appear here:
   - "type" gives a new NAME to an existing type (an abbreviation).
     For example, pos is just another name for int * int.
   - "datatype" creates a brand-new type whose values are built with the
     constructors listed after "=". Pattern matching on a datatype must
     cover every constructor, and the compiler checks this for us. *)

(* A position on the board: (row, col), with (0, 0) at the top-left. *)
type pos = int * int

(* What kind of square is underneath. Boxes and the player are not
   tiles; they sit on top of tiles and are tracked in the state. *)
datatype tile = Wall | Floor | Target

(* The four ways the player can move. A datatype lists every possible
   value, so the compiler can check that a case handles all four. *)
datatype direction = Up | Down | Left | Right

(* A RECORD is like a tuple whose parts have names instead of positions.
   We write { player = (1, 2), boxes = [(1, 3)] } to build one, and
   #player s to read a field. A record cannot be changed after it is
   built; "changing" a field means building a new record.

   state is everything that moves: the player and the boxes.
   The boxes list is always kept sorted (row, then column), so two
   states with the same boxes are equal no matter which box moved last. *)
type state = { player : pos, boxes : pos list }

(* The result of trying one step. Moved and Pushed carry the new state;
   Blocked carries nothing, because nothing changed. The type makes it
   impossible to have a Blocked result with a state, or a successful
   result without one. *)
datatype moveResult = Moved of state | Pushed of state | Blocked

(* Everything the player can type, after parsing. *)
datatype command
  = Move of direction list
  | Undo | Restart | NextLevel | PrevLevel
  | Hint | Solve | Help | Quit
  | NoInput                (* not "Empty": that name is already a Basis exception *)
  | Unknown of string      (* the trimmed, lowercased text, for the error message *)

(* Either a value or an error message. The 'a is a TYPE VARIABLE: a
   level result holds a level, a string list result holds a list, and
   so on. Callers must handle both cases, so an error cannot be ignored. *)
datatype 'a result = Ok of 'a | Err of string

(* One puzzle, as read from the file. It never changes during play. *)
type level = { number : int,                 (* 1-based *)
               name : string,
               grid : tile list list,        (* rows, each padded to width *)
               width : int,
               height : int,
               startPlayer : pos,
               startBoxes : pos list }       (* sorted *)

(* What undo needs to restore one earlier moment exactly. *)
type snapshot = { state : state, moves : int, pushes : int }

(* The whole game at one moment. Every command produces a NEW game value;
   the old one is left untouched. *)
type game = { levels : level list,
              index : int,                   (* 0-based current level *)
              state : state,
              history : snapshot list,       (* most recent first *)
              moves : int,
              pushes : int,
              completed : int list,          (* level numbers, sorted, no duplicates *)
              message : string,
              showHelp : bool }              (* show the help text on the next draw *)

(* What the solver returns. An option is either SOME value or NONE;
   here NONE means "no solution found". *)
type solveResult = { path : direction list option, explored : int }

(* A first-in, first-out queue made of two lists (queue.sml):
   (front, back), where the back list is stored REVERSED. *)
type 'a queue = 'a list * 'a list

(* A binary search tree of states (stateset.sml): the solver's set of
   visited states. A tree is either empty (Leaf) or a Node holding a
   left subtree, one state, and a right subtree. Everything in the left
   subtree is smaller than the node's state, everything in the right
   subtree larger. *)
datatype stateSet = Leaf | Node of stateSet * state * stateSet
