(* tests.sml
   A hand-written test runner. Run from the repository root:
       sml sml/tests.sml

   Each test is one call to check, which prints PASS or FAIL and returns
   the result as a bool. Each group of tests is a list of those bools.
   At the end we count the trues. There is no mutable "passed" counter,
   because SML values cannot change; we count the results instead. *)

use "sml/load.sml";

(* Print PASS or FAIL with the test's name, and return the result. *)
fun check (name : string, ok : bool) : bool =
  let
    val () = print ((if ok then "PASS " else "FAIL ") ^ name ^ "\n")
  in
    ok
  end;

(* ===== util.sml ===== *)

val utilTests = [
  check ("trim removes spaces, tabs, \\r and \\n from both ends",
         trim "  \t hello world \r\n" = "hello world"),
  check ("trim of only spaces is empty", trim "   " = ""),
  check ("toLower", toLower "WwDd HINT" = "wwdd hint"),
  check ("stripLineEnding keeps trailing spaces", stripLineEnding "# @ \r\n" = "# @ "),
  check ("comparePos orders by row, then column",
         comparePos ((1, 5), (2, 0)) = LESS andalso comparePos ((2, 3), (2, 1)) = GREATER
         andalso comparePos ((4, 4), (4, 4)) = EQUAL),
  check ("sortPositions", sortPositions [(2, 1), (0, 5), (2, 0), (1, 1)] = [(0, 5), (1, 1), (2, 0), (2, 1)]),
  check ("removePos removes one occurrence", removePos ((1, 1), [(0, 0), (1, 1), (2, 2)]) = [(0, 0), (2, 2)]),
  check ("insertInt keeps order and skips duplicates",
         insertInt (3, [1, 4]) = [1, 3, 4] andalso insertInt (4, [1, 4]) = [1, 4]),
  check ("intRange", intRange (0, 4) = [0, 1, 2, 3] andalso intRange (3, 3) = []),
  check ("repeatString", repeatString ("ab", 3) = "ababab")
];

(* ===== test helpers ===== *)

(* The error text of a result, or "" if it was Ok. The 'a means this
   works for any kind of result (level result, level list result, ...). *)
fun errorOf (r : 'a result) : string =
  case r of
      Ok _ => ""
    | Err e => e;

(* Parse an inline test board and run a test on it. If the board itself
   is invalid, the test fails (we have no exceptions to stop with). *)
fun withLevel (rows : string list, test : level -> bool) : bool =
  case parseLevel (1, "Test", rows) of
      Ok lvl => test lvl
    | Err _ => false;

(* The real level file, loaded once for the tests that need it. *)
val realLevels : level list =
  case loadLevels "levels/levels.txt" of
      Ok lvls => lvls
    | Err _ => [];

(* The ten level names, in order, as they appear in levels.txt. *)
val expectedNames = [
  "First Push", "Around the Corner", "Side by Side", "Switchback", "The Hallway",
  "Storage Room", "Tight Quarters", "Loading Dock", "Crossroads", "Final Exam"];

(* ===== level.sml ===== *)

val levelTests = [
  check ("valid level", withLevel (["#######", "# @$ .#", "#######"], fn lvl =>
    #width lvl = 7 andalso #height lvl = 3 andalso #startPlayer lvl = (1, 2)
    andalso #startBoxes lvl = [(1, 3)]
    andalso List.nth (#grid lvl, 1) = [Wall, Floor, Floor, Floor, Floor, Target, Wall])),

  check ("ragged rows are padded", withLevel (["  ###", "###@#####", "#$.#"], fn lvl =>
    #width lvl = 9
    andalso List.all (fn row => List.length row = 9) (#grid lvl)
    andalso List.nth (#grid lvl, 2) = [Wall, Floor, Target, Wall, Floor, Floor, Floor, Floor, Floor])),

  check ("box and player on target", withLevel (["#####", "#*+ #", "#$  #", "#####"], fn lvl =>
    #startPlayer lvl = (1, 2) andalso #startBoxes lvl = [(1, 1), (2, 1)]
    andalso List.nth (List.nth (#grid lvl, 1), 2) = Target)),

  check ("zero players",
    errorOf (parseLevel (2, "Nobody", ["#$.#"])) = "Level 2 (Nobody): expected exactly one player, found 0"),
  check ("two players",
    errorOf (parseLevel (1, "Twins", ["#@@$.#"])) = "Level 1 (Twins): expected exactly one player, found 2"),
  check ("no boxes",
    errorOf (parseLevel (1, "Empty", ["#@ #"])) = "Level 1 (Empty): level has no boxes"),
  check ("box/target mismatch",
    errorOf (parseLevel (1, "Uneven", ["#@$$.#"])) = "Level 1 (Uneven): found 2 boxes but 1 targets"),
  check ("bad character",
    errorOf (parseLevel (3, "Typo", ["#####", "#@$x#"]))
      = "Level 3 (Typo): unexpected character 'x' at row 1, column 3"),
  check ("no grid rows",
    errorOf (parseLevel (1, "Blank", [])) = "Level 1 (Blank): level has no grid rows"),

  check ("groups by header and skips blank lines",
    case levelsFromLines ["; One\n", "#@$.#\n", "\n", "   \n", ";  Two  \n", "#.$@#\n"] of
        Ok [a, b] => #name a = "One" andalso #name b = "Two" andalso #number b = 2 andalso #height a = 1
      | _ => false),
  check ("CRLF endings are stripped",
    case levelsFromLines ["; Windows\r\n", "#####\r\n", "#@$.#\r\n", "#####\r\n"] of
        Ok [lvl] => #name lvl = "Windows" andalso #width lvl = 5 andalso #startPlayer lvl = (1, 1)
      | _ => false),
  check ("grid line before any name",
    errorOf (levelsFromLines ["\n", "#@$.#\n", "; Late\n"])
      = "Line 2: grid line found before any level name"),
  check ("error reports the level number",
    errorOf (levelsFromLines ["; Good\n", "#@$.#\n", "; Bad\n", "#@$#\n"])
      = "Level 2 (Bad): found 1 boxes but 0 targets"),
  check ("no levels gives an empty list",
    case levelsFromLines ["\n", "  \n"] of Ok [] => true | _ => false),

  check ("loads the ten shared levels",
    List.length realLevels = 10 andalso map (fn (lvl : level) => #name lvl) realLevels = expectedNames),
  check ("missing file",
    errorOf (loadLevels "no_such_dir/missing.txt") = "Could not open level file: no_such_dir/missing.txt")
];

(* ===== logic.sml ===== *)

(* The start state of a level. *)
fun startOf (lvl : level) : state = { player = #startPlayer lvl, boxes = #startBoxes lvl };

(* A general-purpose test board:
     player (2,2), boxes (2,3) and (2,5), targets (2,6) and (3,6). *)
(* Small boards used by the tests below. cornerBoard is used to check
   which of its squares count as dead corners. *)
val board = ["########",
             "#      #",
             "# @$ $.#",
             "#     .#",
             "########"];

val cornerBoard = ["######",
                   "#    #",
                   "# @$ #",
                   "#   .#",
                   "######"];

val logicTests = [
  check ("outside the grid is a wall", withLevel (["@$."], fn lvl =>
    isWall (lvl, (~1, 0)) andalso isWall (lvl, (0, 3)) andalso not (isWall (lvl, (0, 0))))),

  check ("step onto floor", withLevel (board, fn lvl =>
    tryMove (lvl, startOf lvl, Up) = Moved { player = (1, 2), boxes = [(2, 3), (2, 5)] })),
  check ("blocked by wall", withLevel (board, fn lvl =>
    tryMove (lvl, { player = (1, 2), boxes = [(2, 3), (2, 5)] }, Up) = Blocked)),
  check ("push a box", withLevel (board, fn lvl =>
    tryMove (lvl, startOf lvl, Right) = Pushed { player = (2, 3), boxes = [(2, 4), (2, 5)] })),
  check ("push blocked by a second box", withLevel (board, fn lvl =>
    tryMove (lvl, { player = (2, 3), boxes = [(2, 4), (2, 5)] }, Right) = Blocked)),
  check ("push blocked by a wall", withLevel (["######", "# .@$#", "######"], fn lvl =>
    tryMove (lvl, startOf lvl, Right) = Blocked)),
  check ("push onto a target", withLevel (["#####", "#@$.#", "#####"], fn lvl =>
    case tryMove (lvl, startOf lvl, Right) of
        Pushed s => isSolved (lvl, s)
      | _ => false)),
  check ("push off a target", withLevel (["######", "#@*  #", "######"], fn lvl =>
    isSolved (lvl, startOf lvl) andalso
    (case tryMove (lvl, startOf lvl, Right) of
         Pushed s => #boxes s = [(1, 3)] andalso not (isSolved (lvl, s))
       | _ => false))),
  check ("boxes stay sorted after a push", withLevel (["#######", "# .   #", "#$@$ .#", "#######"], fn lvl =>
    tryMove (lvl, startOf lvl, Right) = Pushed { player = (2, 3), boxes = [(2, 1), (2, 4)] })),
  check ("movedBoxPos", movedBoxPos ({ player = (2, 2), boxes = [] }, Right) = (2, 4)),

  check ("corner is dead", withLevel (cornerBoard, fn lvl =>
    isDeadCorner (lvl, (1, 1)) andalso isDeadCorner (lvl, (1, 4)))),
  check ("corner target is not dead", withLevel (cornerBoard, fn lvl =>
    not (isDeadCorner (lvl, (3, 4))))),
  check ("wall on only one side is not dead", withLevel (cornerBoard, fn lvl =>
    not (isDeadCorner (lvl, (1, 2))) andalso not (isDeadCorner (lvl, (2, 1))))),
  check ("open square is not dead", withLevel (cornerBoard, fn lvl =>
    not (isDeadCorner (lvl, (2, 2)))))
];

(* ===== game.sml ===== *)

(* A one-level game built from an inline board. *)
fun withBoardGame (rows : string list, test : game -> bool) : bool =
  withLevel (rows, fn lvl => test (newGame [lvl]));

(* A game over the ten real levels, starting on level index i. *)
fun withRealGame (i : int, test : game -> bool) : bool =
  case realLevels of
      [] => false
    | lvls => test (loadLevelAt (newGame lvls, i));

(* Replay typed lines, exactly as if the player had typed them.
   foldl threads the game through the list: each line's result is the
   starting game for the next line. *)
fun typeLines (g : game, lines : string list) : game =
  foldl (fn (line, current) => applyCommand (current, parseCommand line)) g lines;

(* A shortest solution for each level (the same ones the solver finds). *)
val referenceSolutions = [
  "dd",
  "sddwdss",
  "waasswwass",
  "wsswaassddwwdw",
  "ddsdddaaawwddddsswwaaasasddd",
  "wddddwwwaasaawasswdddwddssssaaaaaawddddsddwwwaaaawasswdddddsssaaaaaawd",
  "wawdwassddwssdww",
  "sawwaaawwddsdsasswdddwa",
  "wawdwawdssddsddwaaaddwwas",
  "asaawdwwdddwdssswwaassaddsdwwwawdsaaawasssdsa"];

(* Solve every level with its reference solution, level by level,
   pairing each solution with its index 0..9. *)
fun solvesLevel (i : int, solution : string) : bool =
  withRealGame (i, fn g =>
    let val g2 = typeLines (g, [solution])
    in isSolved (currentLevel g2, #state g2) andalso #moves g2 = String.size solution
       andalso #completed g2 = [i + 1]
    end);

(* Pair each item with its index, counting from i: [(0, "dd"), (1, ...), ...]. *)
fun pairWithIndex (i : int, xs : string list) : (int * string) list =
  case xs of
      [] => []
    | x :: rest => (i, x) :: pairWithIndex (i + 1, rest);

(* Put an "n" (next level) between every pair of solutions, but not
   after the last one: ["dd", "n", "sddwdss", "n", ..., "asaaw..."]. *)
fun withNextBetween (sols : string list) : string list =
  case sols of
      [] => []
    | [last] => [last]
    | sol :: rest => sol :: "n" :: withNextBetween rest;

val gameTests = [
  check ("counters update", withBoardGame (board, fn g =>
    let val g2 = typeLines (g, ["wdsd"]) in #moves g2 = 4 andalso #pushes g2 = 1 end)),
  check ("blocked move changes nothing", withBoardGame (board, fn g =>
    let val g2 = typeLines (g, ["w", "w"])
    in #moves g2 = 1 andalso #player (#state g2) = (1, 2) andalso List.length (#history g2) = 1 end)),

  check ("single blocked move", withBoardGame (board, fn g =>
    #message (typeLines (g, ["w", "w"])) = "Blocked!")),
  check ("blocked after some moves", withBoardGame (board, fn g =>
    #message (typeLines (g, ["aa"])) = "Blocked after 1 of 2 moves.")),
  check ("blocked on the first step says Blocked!", withBoardGame (board, fn g =>
    let val g2 = typeLines (g, ["w", "wdd"])
    in #message g2 = "Blocked!" andalso #moves g2 = 1 end)),
  check ("stops at the first blocked move", withBoardGame (board, fn g =>
    let val g2 = typeLines (g, ["wwdd"])
    in #message g2 = "Blocked after 1 of 4 moves." andalso #player (#state g2) = (1, 2)
       andalso #moves g2 = 1 end)),
  check ("success clears the message", withBoardGame (board, fn g =>
    #message (typeLines (g, ["w"])) = "")),
  check ("stops when solved", withRealGame (0, fn g =>
    let val g2 = typeLines (g, ["ddd"])
    in #moves g2 = 2
       andalso #message g2 = "Level complete! 2 moves, 2 pushes. Type n for the next level." end)),
  check ("moving on a solved board shows the win again", withRealGame (0, fn g =>
    let val g2 = typeLines (g, ["dd", "aa"])
    in #moves g2 = 3 andalso #completed g2 = [1]
       andalso #message g2 = "Level complete! 3 moves, 2 pushes. Type n for the next level." end)),

  check ("undo a move", withBoardGame (board, fn g =>
    let val g2 = typeLines (g, ["w", "u"])
    in #state g2 = #state g andalso #moves g2 = 0 andalso #message g2 = "" end)),
  check ("undo a push restores box and counters", withBoardGame (board, fn g =>
    let
      val earlier = typeLines (g, ["w"])
      val later = typeLines (earlier, ["sd", "u", "u"])
    in #state later = #state earlier andalso #moves later = 1 andalso #pushes later = 0 end)),
  check ("undo all the way back", withBoardGame (board, fn g =>
    let val g2 = typeLines (g, ["dwds", "u", "u", "u", "u"])
    in #state g2 = #state g andalso #moves g2 = 0 andalso #pushes g2 = 0 end)),
  check ("undo with empty history", withBoardGame (board, fn g =>
    #message (typeLines (g, ["u"])) = "Nothing to undo.")),
  check ("restart", withBoardGame (board, fn g =>
    let val g2 = typeLines (g, ["dwd", "r"])
    in #state g2 = #state g andalso #moves g2 = 0 andalso #history g2 = []
       andalso #message g2 = "Level restarted."
       andalso #message (typeLines (g2, ["u"])) = "Nothing to undo." end)),

  check ("next and prev", withRealGame (0, fn g =>
    let
      val g1 = typeLines (g, ["p"])
      val g2 = typeLines (g1, ["d", "n"])
      val g3 = typeLines (g2, ["p"])
    in #message g1 = "This is the first level."
       andalso #message g2 = "Level 2: Around the Corner" andalso #index g2 = 1
       andalso #moves g2 = 0 andalso #history g2 = []
       andalso #state g3 = levelStartState (currentLevel g3) end)),
  check ("next on the last level", withRealGame (9, fn g =>
    let val g2 = typeLines (g, ["n"])
    in #index g2 = 9 andalso #message g2 = "This is the last level." end)),

  check ("reference solutions solve every level",
    List.all solvesLevel (pairWithIndex (0, referenceSolutions))),
  check ("all-levels message", withRealGame (0, fn g =>
    let
      val g2 = typeLines (g, withNextBetween referenceSolutions)
    in #completed g2 = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
       andalso #message g2 = "Level complete! 45 moves, 16 pushes. You have completed every level!" end)),
  check ("completed survives a level change", withRealGame (0, fn g =>
    let val g2 = typeLines (g, ["dd", "n", "p"])
    in #completed g2 = [1] andalso not (isSolved (currentLevel g2, #state g2)) end)),

  check ("stuck warning after a bad push", withRealGame (1, fn g =>
    #message (typeLines (g, ["ssdw"])) = ""
    andalso #message (typeLines (g, ["ssdw", "dwa"])) = msgStuck)),
  check ("stuck beats blocked", withRealGame (1, fn g =>
    #message (typeLines (g, ["ssdwdwa", "a"])) = msgStuck)),
  check ("undo clears the stuck warning", withRealGame (1, fn g =>
    #message (typeLines (g, ["ssdwdwa", "u"])) = "")),

  check ("help shows for one screen only", withRealGame (0, fn g =>
    #showHelp (typeLines (g, ["w", "w", "help"]))
    andalso #message (typeLines (g, ["w", "w", "help"])) = ""
    andalso not (#showHelp (typeLines (g, ["help", ""]))))),
  check ("unknown command message", withRealGame (0, fn g =>
    #message (typeLines (g, ["   HeLLo  "])) = "Unknown command: hello. Type help for commands."))
];

val commandTests = [
  check ("WWdd is a move list", parseCommand "WWdd" = Move [Up, Up, Right, Right]),
  check ("padded word command", parseCommand "  hint " = Hint),
  check ("empty line", parseCommand "" = NoInput andalso parseCommand "  \r\n" = NoInput),
  check ("unknown", parseCommand "x" = Unknown "x"),
  check ("mixed letters are not moves", parseCommand "wq" = Unknown "wq"),
  check ("single-letter commands",
    parseCommand "u" = Undo andalso parseCommand "R" = Restart andalso parseCommand "n" = NextLevel
    andalso parseCommand "p" = PrevLevel andalso parseCommand "q\n" = Quit)
];

(* ===== queue.sml and stateset.sml ===== *)

(* Take everything out of a queue, oldest first. *)
fun drainQueue (q : int queue) : int list =
  case dequeue q of
      NONE => []
    | SOME (x, rest) => x :: drainQueue rest;

(* Three states for testing the comparison and the state set. A and B
   differ only in one box; A and C differ only in the player. *)
val stateA = { player = (1, 1), boxes = [(2, 2), (3, 3)] };
val stateB = { player = (1, 1), boxes = [(2, 2), (3, 4)] };
val stateC = { player = (0, 5), boxes = [(2, 2), (3, 3)] };

val structureTests = [
  check ("queue is first in, first out",
    drainQueue (enqueue (3, enqueue (2, enqueue (1, emptyQueue)))) = [1, 2, 3]),
  check ("queue mixes enqueue and dequeue",
    case dequeue (enqueue (2, enqueue (1, emptyQueue))) of
        SOME (1, rest) => drainQueue (enqueue (3, rest)) = [2, 3]
      | _ => false),
  check ("empty queue", case dequeue (emptyQueue : int queue) of NONE => true | SOME _ => false),
  check ("compareState: player first, then boxes",
    compareState (stateC, stateA) = LESS andalso compareState (stateA, stateB) = LESS
    andalso compareState (stateA, stateA) = EQUAL),
  check ("set membership",
    let val t = setInsert (stateB, setInsert (stateA, Leaf))
    in setMember (stateA, t) andalso setMember (stateB, t) andalso not (setMember (stateC, t)) end),
  check ("inserting twice keeps one copy",
    let val t = setInsert (stateA, setInsert (stateA, Leaf))
    in t = Node (Leaf, stateA, Leaf) end)
];

(* ===== solver.sml ===== *)

(* (shortest solution, states explored) for each level. The Python tests expect the same values. *)
val expectedSolver = [
  ("dd", 13),
  ("sddwdss", 159),
  ("waasswwass", 376),
  ("wsswaassddwwdw", 461),
  ("ddsdddaaawwddddsswwaaasasddd", 1155),
  ("wddddwwwaasaawasswdddwddssssaaaaaawddddsddwwwaaaawasswdddddsssaaaaaawd", 4076),
  ("wawdwassddwssdww", 3992),
  ("sawwaaawwddsdsasswdddwa", 6700),
  ("wawdwawdssddsddwaaaddwwas", 8995),
  ("asaawdwwdddwdssswwaassaddsdwwwawdsaaawasssdsa", 86161)];

(* A path as its move keys, such as [Up, Right] as "wd". *)
fun pathText (ds : direction list) : string = String.concat (map directionKey ds);

(* One check per level, so a mismatch names the level. *)
fun solverLevelChecks (lvls : level list, expected : (string * int) list) : bool list =
  case (lvls, expected) of
      (lvl :: moreLevels, (path, explored) :: moreExpected) =>
        check ("solver matches the reference table: level " ^ Int.toString (#number lvl),
          let val r = solve (lvl, levelStartState lvl, searchLimit)
          in case #path r of
                 SOME ds => pathText ds = path andalso List.length ds = String.size path
                            andalso #explored r = explored
               | NONE => false
          end)
        :: solverLevelChecks (moreLevels, moreExpected)
    | _ => [];

val solverTests =
  check ("all ten levels are checked", List.length realLevels = 10)
  :: solverLevelChecks (realLevels, expectedSolver)
  @ [
  check ("already solved", withLevel (["#####", "#@* #", "#####"], fn lvl =>
    solve (lvl, startOf lvl, searchLimit) = { path = SOME [], explored = 1 })),
  check ("stuck box", withLevel (["######", "#$ @.#", "######"], fn lvl =>
    solve (lvl, startOf lvl, searchLimit) = { path = NONE, explored = 0 })),
  check ("search limit", withRealGame (4, fn g =>
    solve (currentLevel g, #state g, 10) = { path = NONE, explored = 10 })),
  check ("solves from the current position", withRealGame (0, fn g =>
    let
      val g2 = typeLines (g, ["s"])
      val r = solve (currentLevel g2, #state g2, searchLimit)
    in case #path r of
           SOME ds => ds = [Up, Right, Right]
                      andalso (let val g3 = applyMoves (g2, ds)
                               in isSolved (currentLevel g3, #state g3) end)
         | NONE => false
    end))
];

(* ===== summary ===== *)

(* Every test result in one list, then count the passes. *)
val allResults = utilTests @ levelTests @ logicTests @ gameTests @ commandTests
                 @ structureTests @ solverTests;

val passedCount = List.length (List.filter (fn ok => ok) allResults);
val failedCount = List.length allResults - passedCount;
val () = print ("\n" ^ Int.toString passedCount ^ " passed, " ^ Int.toString failedCount ^ " failed\n");
val _ = OS.Process.exit (if failedCount = 0 then OS.Process.success else OS.Process.failure);
