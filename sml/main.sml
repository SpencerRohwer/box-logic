(* main.sml
   The ONLY file that reads input or prints the game. Everything it
   calls (parseCommand, applyCommand, render, solve) is pure; this file
   just connects them to the keyboard and the screen. *)

(* Relative to the CURRENT directory, so the game must be started from
   the repository root. The Basis Library has no simple way to find the
   location of the running script. *)
val levelFilePath = "levels/levels.txt"

(* Pause between frames when the solve command animates a solution. *)
val animationDelay = 0.15        (* seconds between frames of the solve animation *)

(* Messages that only the game loop shows (identical in the Python version). *)
val msgGoodbye = "Thanks for playing Box Logic!"
val msgSolving = "Solving..."
val msgAlreadySolved = "Level already solved."
val msgNoSolution = "No solution found from here within the search limit. Try undo (u) or restart (r)."

(* print, then flush so the text appears immediately. *)
fun printNow (text : string) : unit =
  let
    val () = print text
  in
    TextIO.flushOut TextIO.stdOut
  end

(* Print "Solving..." and run the solver from the current position. *)
fun solveCurrent (g : game) : solveResult =
  let
    val () = printNow (msgSolving ^ "\n")
  in
    solve (currentLevel g, #state g, searchLimit)
  end

(* hint: show the first move only; the board does not change. *)
fun runHint (g : game) : game =
  if isSolved (currentLevel g, #state g) then setMessage (g, msgAlreadySolved)
  else
    case #path (solveCurrent g) of
        NONE => setMessage (g, msgNoSolution)
      | SOME [] => setMessage (g, msgAlreadySolved)      (* cannot happen: checked above *)
      | SOME (d :: rest) =>
          setMessage (g, "Hint: move " ^ directionName d ^ " (" ^ directionKey d ^ "). Solution length: "
                         ^ Int.toString (List.length (d :: rest)) ^ " moves.")

(* Pause for the given number of seconds.
   OS.Process.sleep would be the natural choice, but in SML/NJ on Windows
   it returns almost immediately: measured, a 0.15 s sleep took 0 ms and
   even a 2 s sleep took about 15 ms. So we wait with the stopwatch from
   the benchmark instead: start a timer, then keep reading it until
   enough time has passed. This is a "busy wait": the loop keeps the CPU
   busy for the length of the pause, which is fine for 0.15 s.
   The loop is TAIL RECURSIVE (the recursive call is the last thing
   done), so it runs in constant stack space, just like a while loop. *)
fun waitUntil (timer : Timer.real_timer, secs : real) : unit =
  if Time.toReal (Timer.checkRealTimer timer) < secs then waitUntil (timer, secs)
  else ()

(* Wait for secs seconds: start a new timer, then wait until it passes secs. *)
fun pause (secs : real) : unit = waitUntil (Timer.startRealTimer (), secs)

(* Play a solution one move at a time: apply the move (a real move,
   counted and undoable), draw it, pause, and continue with the rest. *)
fun animate (g : game, ds : direction list) : game =
  case ds of
      [] => g
    | d :: rest =>
        let
          val g2 = applyMoves (g, [d])
          val () = printNow (render g2)
          val () = pause animationDelay
        in
          animate (g2, rest)
        end

(* solve: animate the whole solution from here, then report it. *)
fun runSolve (g : game) : game =
  if isSolved (currentLevel g, #state g) then setMessage (g, msgAlreadySolved)
  else
    let
      val result = solveCurrent g
    in
      case #path result of
          NONE => setMessage (g, msgNoSolution)
        | SOME ds =>
            setMessage (animate (g, ds), "Solved in " ^ Int.toString (List.length ds)
                                         ^ " moves. Explored " ^ Int.toString (#explored result)
                                         ^ " states.")
    end

(* The game loop: draw, read one line, compute the next game, repeat.
   It is TAIL RECURSIVE: the recursive call is the very last thing done,
   so SML reuses the same stack space, and it works like a while loop
   that can run forever. The "current game" is simply the parameter g;
   each turn passes a new game to the next call. *)
fun gameLoop (g : game) : unit =
  let
    val () = printNow (render g ^ "Command: ")     (* flushed, so the prompt shows before we wait *)
  in
    case TextIO.inputLine TextIO.stdIn of
        NONE => print ("\n" ^ msgGoodbye ^ "\n")           (* end of input: Ctrl+Z / Ctrl+D *)
      | SOME line =>
          (case parseCommand line of
               Quit => print ("\n" ^ msgGoodbye ^ "\n")
             | Hint => gameLoop (runHint g)
             | Solve => gameLoop (runSolve g)
             | cmd => gameLoop (applyCommand (g, cmd)))
  end

(* Load the levels, then play. On a loading error, print it and exit
   with a failure status. OS.Process.exit never returns, so its result
   type fits wherever a value is needed (here, unit). *)
fun main () : unit =
  case loadLevels levelFilePath of
      Err msg =>
        let
          val () = print (msg ^ "\n")
        in
          OS.Process.exit OS.Process.failure
        end
    | Ok lvls => gameLoop (newGame lvls)
