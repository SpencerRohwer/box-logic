(* render.sml
   render : game -> string builds the WHOLE screen as one string.
   It prints nothing itself; main.sml prints the string. That keeps
   this file pure, so it could be tested like any other function. *)

(* ESC is character 27. SML string escapes are three DECIMAL digits,
   so "\027" is ESC (in Python it is "\x1b", which is hexadecimal). *)
val esc = "\027"
val reset = esc ^ "[0m"
val clearScreen = esc ^ "[2J" ^ esc ^ "[H"     (* clear, then cursor to the top-left *)

(* The seven ways a square can look. *)
val cellWall = esc ^ "[44m" ^ "  " ^ reset
val cellFloor = "  "
val cellTarget = esc ^ "[31m" ^ "()" ^ reset
val cellBox = esc ^ "[33m" ^ "[]" ^ reset
val cellBoxOnTarget = esc ^ "[1;32m" ^ "[]" ^ reset
val cellPlayer = esc ^ "[1;36m" ^ "@@" ^ reset
val cellPlayerOnTarget = esc ^ "[1;36;41m" ^ "@@" ^ reset

(* Multi-line texts are written as a list of lines and joined with "\n".
   (\" is a double quote inside a string.) *)
val helpLines = [
  "HOW TO PLAY",
  "  Push every box ([]) onto a target (()). You can push one box at a time,",
  "  and you can never pull. A box pushed into a corner is stuck for good.",
  "",
  "COMMANDS",
  "  w a s d   move up / left / down / right (e.g. \"wwdd\" moves several times)",
  "  u         undo the last move",
  "  r         restart this level",
  "  n / p     next / previous level",
  "  hint      show the next move of a solution",
  "  solve     solve the level from here (animated)",
  "  help      show this help",
  "  q         quit"]

(* The two command lines at the bottom of the normal screen. *)
val commandLines = [
  "Commands: w a s d = move   u = undo   r = restart   n/p = next/prev level",
  "          hint   solve   help   q = quit"]

(* Join lines, ending EVERY line (including the last) with "\n". *)
fun linesToText (lines : string list) : string =
  String.concat (map (fn line => line ^ "\n") lines)

(* How one square looks. The case tries the patterns in order, so a
   wall wins over everything, the player over a box, and so on. The
   compiler checks that every combination of (tile, player here?,
   box here?) is covered by some pattern. *)
fun cellText (lvl : level, s : state, p : pos) : string =
  case (tileAt (lvl, p), p = #player s, hasBox (s, p)) of
      (Wall, _, _) => cellWall
    | (Target, true, _) => cellPlayerOnTarget
    | (_, true, _) => cellPlayer
    | (Target, _, true) => cellBoxOnTarget
    | (_, _, true) => cellBox
    | (Target, _, _) => cellTarget
    | (Floor, _, _) => cellFloor

(* One board row: 2-space indent, then every cell, then a newline. *)
fun boardRow (lvl : level, s : state, r : int) : string =
  "  " ^ String.concat (map (fn c => cellText (lvl, s, (r, c))) (intRange (0, #width lvl))) ^ "\n"

(* The completed level numbers separated by spaces, or "none". *)
fun completedText (done : int list) : string =
  case done of
      [] => "none"
    | _ => joinWith (" ", map Int.toString done)

(* The message line: ">" alone when there is no message. *)
fun messageLine (msg : string) : string =
  if msg = "" then ">\n" else "> " ^ msg ^ "\n"

(* Build the WHOLE screen as one string: clear-screen codes, title,
   counters, board, legend, message, and then either the help text or
   the command lines. It prints nothing; main.sml prints the result. *)
fun render (g : game) : string =
  let
    val lvl = currentLevel g
    val s = #state g
  in
    String.concat [
      clearScreen,
      "BOX LOGIC\n",
      "Level " ^ Int.toString (#number lvl) ^ " of " ^ Int.toString (List.length (#levels g))
        ^ ": " ^ #name lvl ^ "\n",
      "Moves: " ^ Int.toString (#moves g) ^ "   Pushes: " ^ Int.toString (#pushes g)
        ^ "   Completed: " ^ completedText (#completed g) ^ "\n",
      "\n",
      String.concat (map (fn r => boardRow (lvl, s, r)) (intRange (0, #height lvl))),
      "\n",
      "Legend: " ^ cellPlayer ^ " you   " ^ cellBox ^ " box   " ^ cellTarget ^ " target   "
        ^ "(green " ^ cellBoxOnTarget ^ " = box on target)\n",
      "\n",
      messageLine (#message g),
      "\n",
      linesToText (if #showHelp g then helpLines else commandLines)
    ]
  end
