(* level.sml
   Reading the level file and turning text into checked level values.

   Nothing here raises an exception. Every function that can fail
   returns a "result" (Ok value or Err message), and the caller must
   look at it with a case. The single exception handler in the whole
   program is in readLines, where the Basis Library's TextIO.openIn
   gives us no other choice. *)

(* What a level character means: (tile underneath, has a box, has the player).
   An OPTION is either SOME value or NONE. NONE here means "not a legal
   level character". *)
fun charToCell (c : char) : (tile * bool * bool) option =
  case c of
      #"#" => SOME (Wall, false, false)
    | #" " => SOME (Floor, false, false)
    | #"." => SOME (Target, false, false)
    | #"$" => SOME (Floor, true, false)
    | #"*" => SOME (Target, true, false)
    | #"@" => SOME (Floor, false, true)
    | #"+" => SOME (Target, false, true)
    | _ => NONE

(* ----- building the grid ----- *)

(* Convert one row's characters to tiles. If a character is illegal,
   return the error for its row and column instead. *)
fun rowToTiles (prefix : string, r : int, c : int, chars : char list) : tile list result =
  case chars of
      [] => Ok []
    | ch :: rest =>
        (case charToCell ch of
             NONE => Err (prefix ^ "unexpected character '" ^ String.str ch ^ "' at row "
                          ^ Int.toString r ^ ", column " ^ Int.toString c)
           | SOME (t, _, _) =>
               (* This square is fine; convert the rest of the row, then
                  put this tile on the front. An error further along the
                  row is passed straight back up. *)
               (case rowToTiles (prefix, r, c + 1, rest) of
                    Err e => Err e
                  | Ok ts => Ok (t :: ts)))

(* Convert every row; stop at the first row with an error. *)
fun rowsToGrid (prefix : string, r : int, rows : string list) : tile list list result =
  case rows of
      [] => Ok []
    | row :: rest =>
        (case rowToTiles (prefix, r, 0, String.explode row) of
             Err e => Err e
           | Ok tiles =>
               (case rowsToGrid (prefix, r + 1, rest) of
                    Err e => Err e
                  | Ok more => Ok (tiles :: more)))

(* A list of n Floor tiles, used to pad short rows. *)
fun floorRun (n : int) : tile list =
  if n <= 0 then [] else Floor :: floorRun (n - 1)

(* Pad a short row on the right with Floor, up to the full width.
   @ joins two lists. *)
fun padRow (width : int, row : tile list) : tile list =
  row @ floorRun (width - List.length row)

(* ----- finding things in the text ----- *)

(* Pair every character with its position: [((0,0), #"#"), ((0,1), #" "), ...]. *)
fun indexRow (r : int, c : int, chars : char list) : (pos * char) list =
  case chars of
      [] => []
    | ch :: rest => ((r, c), ch) :: indexRow (r, c + 1, rest)

(* indexRow for every row of a level, numbering the rows from r. *)
fun indexRows (r : int, rows : string list) : (pos * char) list =
  case rows of
      [] => []
    | row :: rest => indexRow (r, 0, String.explode row) @ indexRows (r + 1, rest)

(* The positions of every character in "wanted". The cells are in
   row-major order (row by row, left to right), so the result is already
   sorted by row, then column. *)
fun positionsOf (cells : (pos * char) list, wanted : char list) : pos list =
  map (fn (p, _) => p)
      (List.filter (fn (_, ch : char) => List.exists (fn w => w = ch) wanted) cells)

(* ----- one level ----- *)

(* Build and check one level. The checks run in a fixed order (same as Python), and
   the first failure is returned as Err. *)
fun parseLevel (number : int, name : string, rows : string list) : level result =
  let
    val prefix = "Level " ^ Int.toString number ^ " (" ^ name ^ "): "
  in
    (* Check 1: every character is legal (while building the grid). *)
    case rowsToGrid (prefix, 0, rows) of
        Err e => Err e
      | Ok grid =>
          let
            val cells = indexRows (0, rows)
            val players = positionsOf (cells, [#"@", #"+"])
            val boxes = positionsOf (cells, [#"$", #"*"])
            val targets = positionsOf (cells, [#".", #"*", #"+"])
            val width = foldl (fn (row, w) => Int.max (List.length row, w)) 0 grid
          in
            (* Checks 2 to 5. The player check uses a case on the list
               itself: exactly one player means the list has the shape [p]. *)
            if List.length grid = 0 then
              Err (prefix ^ "level has no grid rows")
            else
              case players of
                  [p] =>
                    if List.length boxes = 0 then
                      Err (prefix ^ "level has no boxes")
                    else if List.length boxes <> List.length targets then
                      Err (prefix ^ "found " ^ Int.toString (List.length boxes) ^ " boxes but "
                           ^ Int.toString (List.length targets) ^ " targets")
                    else
                      Ok { number = number,
                           name = name,
                           grid = map (fn row => padRow (width, row)) grid,
                           width = width,
                           height = List.length grid,
                           startPlayer = p,
                           startBoxes = boxes }
                | _ =>
                    Err (prefix ^ "expected exactly one player, found "
                         ^ Int.toString (List.length players))
          end
  end

(* ----- grouping file lines into levels ----- *)

(* Walk the lines once. "groups" collects (name, rows) pairs built so
   far, most recent first, with each group's rows also most recent first
   (adding to the front of a list is cheap; we reverse once at the end). *)
fun splitLoop (lineNum : int, lines : string list,
               groups : (string * string list) list) : (string * string list) list result =
  case lines of
      [] => Ok (List.rev (map (fn (name, rows) => (name, List.rev rows)) groups))
    | raw :: rest =>
        let
          val line = stripLineEnding raw
        in
          if trim line = "" then
            splitLoop (lineNum + 1, rest, groups)                      (* blank: skip *)
          else if String.isPrefix ";" line then
            (* A new level: its name is everything after the ";", trimmed. *)
            splitLoop (lineNum + 1, rest,
                       (trim (String.substring (line, 1, String.size line - 1)), []) :: groups)
          else
            case groups of
                [] => Err ("Line " ^ Int.toString lineNum ^ ": grid line found before any level name")
              | (name, rows) :: older =>
                  splitLoop (lineNum + 1, rest, (name, line :: rows) :: older)
        end

(* Split the file's lines into (name, grid rows) groups, one per level.
   splitLoop does the work; this starts it at line 1 with no groups. *)
fun splitLevels (lines : string list) : (string * string list) list result =
  splitLoop (1, lines, [])

(* Parse each group, numbering the levels from 1. *)
fun parseGroups (number : int, groups : (string * string list) list) : level list result =
  case groups of
      [] => Ok []
    | (name, rows) :: rest =>
        (case parseLevel (number, name, rows) of
             Err e => Err e
           | Ok lvl =>
               (case parseGroups (number + 1, rest) of
                    Err e => Err e
                  | Ok lvls => Ok (lvl :: lvls)))

(* All the work on a list of raw lines, with no file involved, so tests
   can use inline strings. (Python's parse_levels does the same job.) *)
fun levelsFromLines (lines : string list) : level list result =
  case splitLevels lines of
      Err e => Err e
    | Ok groups => parseGroups (1, groups)

(* ----- the file (the only I/O in this file) ----- *)

(* Read lines until TextIO.inputLine returns NONE (end of file). Each
   line still ends in "\n"; splitLoop removes it. *)
fun readAllLines (ins : TextIO.instream, acc : string list) : string list =
  case TextIO.inputLine ins of
      NONE => List.rev acc
    | SOME line => readAllLines (ins, line :: acc)

(* TextIO.openIn RAISES the exception IO.Io if the file cannot be opened.
   This "handle" is the one exception handler in the program: it turns
   the exception into an ordinary NONE right away, at the boundary with
   the outside world. *)
fun readLines (path : string) : string list option =
  case (SOME (TextIO.openIn path) handle IO.Io _ => NONE) of
      NONE => NONE
    | SOME ins =>
        let
          val lines = readAllLines (ins, [])
          val () = TextIO.closeIn ins
        in
          SOME lines
        end

(* Read and parse the whole level file. The result is Ok with every
   level, or Err with the first problem found, including a file that
   cannot be opened or contains no levels. *)
fun loadLevels (path : string) : level list result =
  case readLines path of
      NONE => Err ("Could not open level file: " ^ path)
    | SOME lines =>
        (case levelsFromLines lines of
             Err e => Err e
           | Ok [] => Err ("No levels found in " ^ path)
           | Ok lvls => Ok lvls)
