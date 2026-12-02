(* game.sml
   Command parsing and game-state transitions. Everything here is pure:
   each function takes a game and returns a NEW game. Nothing is
   printed or read; main.sml does all of that. *)

(* Message strings (identical in the Python version). *)
val msgWelcome = "Welcome to Box Logic! Push every box onto a target. Type help for commands."
val msgBlocked = "Blocked!"
val msgStuck = "Warning: a box is stuck in a corner. Undo (u) or restart (r)."
val msgNothingToUndo = "Nothing to undo."
val msgRestarted = "Level restarted."
val msgLastLevel = "This is the last level."
val msgFirstLevel = "This is the first level."

(* ----- parsing commands ----- *)

(* The direction for one move key, or NONE if the character is not a
   move key. option is SML's way to say "maybe there is no answer". *)
fun charToDirection (c : char) : direction option =
  case c of
      #"w" => SOME Up
    | #"s" => SOME Down
    | #"a" => SOME Left
    | #"d" => SOME Right
    | _ => NONE

(* SOME list of directions if EVERY character is w, a, s, or d; otherwise NONE. *)
fun charsToDirections (cs : char list) : direction list option =
  case cs of
      [] => SOME []
    | c :: rest =>
        (case (charToDirection c, charsToDirections rest) of
             (SOME d, SOME ds) => SOME (d :: ds)
           | _ => NONE)

(* Trim and lowercase, then match the exact command words. Anything else
   is a move list if it is made only of w/a/s/d, or Unknown otherwise.
   ("" is matched first, so an empty line is never an empty move list.) *)
fun parseCommand (line : string) : command =
  let
    val text = toLower (trim line)
  in
    case text of
        "" => NoInput
      | "u" => Undo
      | "r" => Restart
      | "n" => NextLevel
      | "p" => PrevLevel
      | "hint" => Hint
      | "solve" => Solve
      | "help" => Help
      | "q" => Quit
      | _ =>
          (case charsToDirections (String.explode text) of
               SOME ds => Move ds
             | NONE => Unknown text)
  end

(* ----- small record helpers -----
   SML has no "copy this record but change one field" syntax, so every
   change rebuilds the whole game record. These helpers keep that in one
   place. Every command goes through setMessage, which also turns the
   help screen off; only the Help command turns it back on. *)

(* The same game with a new message (and the help screen off). *)
fun setMessage (g : game, msg : string) : game =
  { levels = #levels g, index = #index g, state = #state g, history = #history g,
    moves = #moves g, pushes = #pushes g, completed = #completed g,
    message = msg, showHelp = false }

(* The same game with the help screen on and the message cleared. *)
fun showHelpScreen (g : game) : game =
  { levels = #levels g, index = #index g, state = #state g, history = #history g,
    moves = #moves g, pushes = #pushes g, completed = #completed g,
    message = "", showHelp = true }

(* The level being played. #index g is always a valid index, because
   nextLevel and prevLevel check the bounds before changing it. *)
fun currentLevel (g : game) : level = List.nth (#levels g, #index g)

(* A level's starting position as a state (player plus boxes). *)
fun levelStartState (lvl : level) : state = { player = #startPlayer lvl, boxes = #startBoxes lvl }

(* ----- levels ----- *)

(* A fresh copy of level i: start positions, zero counters, empty
   history. The completed list and the message are kept. (No copying of
   the box list is needed: the level's list can never be changed.) *)
fun loadLevelAt (g : game, i : int) : game =
  let
    val lvl = List.nth (#levels g, i)
  in
    { levels = #levels g, index = i, state = levelStartState lvl, history = [],
      moves = 0, pushes = 0, completed = #completed g,
      message = #message g, showHelp = false }
  end

(* The game at startup. The levels list is never empty here, because
   loadLevels reports an error instead of returning no levels. *)
fun newGame (lvls : level list) : game =
  loadLevelAt ({ levels = lvls, index = 0, state = { player = (0, 0), boxes = [] },
                 history = [], moves = 0, pushes = 0, completed = [],
                 message = msgWelcome, showHelp = false }, 0)

(* The message shown after changing level, such as "Level 2: Around the Corner". *)
fun levelChangedMessage (g : game) : string =
  "Level " ^ Int.toString (#number (currentLevel g)) ^ ": " ^ #name (currentLevel g)

(* Reload the current level from its start. The history is emptied,
   so a restart cannot be undone. *)
fun restart (g : game) : game = setMessage (loadLevelAt (g, #index g), msgRestarted)

(* Go to the next level, unless this is already the last one. *)
fun nextLevel (g : game) : game =
  if #index g >= List.length (#levels g) - 1 then setMessage (g, msgLastLevel)
  else
    let val g2 = loadLevelAt (g, #index g + 1)
    in setMessage (g2, levelChangedMessage g2) end

(* Go to the previous level, unless this is already the first one. *)
fun prevLevel (g : game) : game =
  if #index g = 0 then setMessage (g, msgFirstLevel)
  else
    let val g2 = loadLevelAt (g, #index g - 1)
    in setMessage (g2, levelChangedMessage g2) end

(* ----- moves ----- *)

(* One successful step: remember the current moment as a snapshot on
   the history, then install the new state and add to the counters. *)
fun stepGame (g : game, s : state, pushed : bool) : game =
  { levels = #levels g, index = #index g, state = s,
    history = { state = #state g, moves = #moves g, pushes = #pushes g } :: #history g,
    moves = #moves g + 1,
    pushes = if pushed then #pushes g + 1 else #pushes g,
    completed = #completed g, message = #message g, showHelp = false }

(* Perform moves one at a time. Returns the new game, how
   many moves succeeded, and whether a move was blocked. Stops at the
   first blocked move, or as soon as the level is solved. *)
fun runMoves (g : game, ds : direction list, done : int) : game * int * bool =
  case ds of
      [] => (g, done, false)
    | d :: rest =>
        let
          (* Turn the three possible results into "nothing" or
             "a new state, and whether it was a push". *)
          val step =
            case tryMove (currentLevel g, #state g, d) of
                Blocked => NONE
              | Moved s => SOME (s, false)
              | Pushed s => SOME (s, true)
        in
          case step of
              NONE => (g, done, true)
            | SOME (s, pushed) =>
                let
                  val g2 = stepGame (g, s, pushed)
                in
                  if isSolved (currentLevel g2, #state g2) then (g2, done + 1, false)
                  else runMoves (g2, rest, done + 1)
                end
        end

(* Mark the current level completed and set the matching win message. *)
fun recordWin (g : game) : game =
  let
    val lvl = currentLevel g
    val completed = insertInt (#number lvl, #completed g)
    val text = "Level complete! " ^ Int.toString (#moves g) ^ " moves, "
               ^ Int.toString (#pushes g) ^ " pushes."
    val ending = if List.length completed = List.length (#levels g)
                 then " You have completed every level!"
                 else " Type n for the next level."
  in
    { levels = #levels g, index = #index g, state = #state g, history = #history g,
      moves = #moves g, pushes = #pushes g, completed = completed,
      message = text ^ ending, showHelp = false }
  end

(* Run the moves, then pick ONE message by priority:
   win, then stuck warning, then blocked, then empty. *)
fun applyMoves (g : game, ds : direction list) : game =
  let
    val (g2, done, blocked) = runMoves (g, ds, 0)
    val lvl = currentLevel g2
  in
    if done > 0 andalso isSolved (lvl, #state g2) then recordWin g2
    else if anyStuck (lvl, #state g2) then setMessage (g2, msgStuck)
    else if blocked andalso done = 0 then setMessage (g2, msgBlocked)
    else if blocked then
      setMessage (g2, "Blocked after " ^ Int.toString done ^ " of "
                      ^ Int.toString (List.length ds) ^ " moves.")
    else setMessage (g2, "")
  end

(* ----- undo ----- *)

(* Undo with snapshots: the most recent snapshot on the history is the
   exact moment before the last step, so we simply go back to it. No
   move has to be reversed. *)
fun undo (g : game) : game =
  case #history g of
      [] => setMessage (g, msgNothingToUndo)
    | snap :: older =>
        let
          val g2 = { levels = #levels g, index = #index g, state = #state snap,
                     history = older, moves = #moves snap, pushes = #pushes snap,
                     completed = #completed g, message = "", showHelp = false }
        in
          if anyStuck (currentLevel g2, #state g2) then setMessage (g2, msgStuck) else g2
        end

(* ----- dispatch ----- *)

(* Every command, as a new game. Hint, Solve, and Quit are handled by
   main.sml before this is called (they print, sleep, or exit), but they
   are still listed here, so the case covers every constructor and the
   compiler can check it. *)
fun applyCommand (g : game, cmd : command) : game =
  case cmd of
      Move ds => applyMoves (g, ds)
    | Undo => undo g
    | Restart => restart g
    | NextLevel => nextLevel g
    | PrevLevel => prevLevel g
    | Help => showHelpScreen g
    | NoInput => setMessage (g, "")
    | Unknown text => setMessage (g, "Unknown command: " ^ text ^ ". Type help for commands.")
    | Hint => g
    | Solve => g
    | Quit => g
