(* benchmark.sml
   Time the solver on every level from its start.
   From the repository root:
       sml sml/benchmark.sml
   Each level is solved benchRuns times and the fastest time is kept. *)

use "sml/load.sml";

(* How many times each level is solved; the fastest time is kept. *)
val benchRuns = 3

(* Text padded with spaces to a column width, on the right (left-aligned)
   or on the left (right-aligned). *)
fun padRight (s : string, width : int) : string = s ^ repeatString (" ", width - String.size s)
fun padLeft (s : string, width : int) : string = repeatString (" ", width - String.size s) ^ s

(* One timed solve, in milliseconds. Timer.startRealTimer starts a
   stopwatch; Timer.checkRealTimer reads it as a Time.time value;
   Time.toReal turns that into seconds as a real number. *)
fun timeSolve (lvl : level) : real * solveResult =
  let
    val timer = Timer.startRealTimer ()
    val result = solve (lvl, levelStartState lvl, searchLimit)
    val ms = Time.toReal (Timer.checkRealTimer timer) * 1000.0
  in
    (ms, result)
  end

(* The fastest of n runs. *)
fun bestOf (lvl : level, n : int) : real * solveResult =
  let
    val (ms, result) = timeSolve lvl
  in
    if n <= 1 then (ms, result)
    else
      let val (bestMs, _) = bestOf (lvl, n - 1)
      in if ms < bestMs then (ms, result) else (bestMs, result) end
  end

(* Real.fmt (StringCvt.FIX (SOME 1)) formats a real with exactly one
   decimal place, like Python's f"{x:.1f}". *)
fun fmtMs (ms : real) : string = Real.fmt (StringCvt.FIX (SOME 1)) ms

(* The Moves column: the solution length, or "-" if there is no solution. *)
fun movesText (r : solveResult) : string =
  case #path r of
      NONE => "-"
    | SOME ds => Int.toString (List.length ds)

(* One row of the results table, padded into the same columns as the
   Python benchmark. *)
fun benchRow (lvl : level, ms : real, r : solveResult) : string =
  padRight (Int.toString (#number lvl), 7) ^ padRight (#name lvl, 21)
  ^ padLeft (movesText r, 5) ^ padLeft (Int.toString (#explored r), 10)
  ^ padLeft (fmtMs ms, 12) ^ "\n"

(* Benchmark each level, printing its row as soon as it is done, and
   return the total of the fastest times. *)
fun benchAll (lvls : level list, total : real) : real =
  case lvls of
      [] => total
    | lvl :: rest =>
        let
          val (ms, r) = bestOf (lvl, benchRuns)
          val () = print (benchRow (lvl, ms, r))
        in
          benchAll (rest, total + ms)
        end

(* Load the levels, print the table header, benchmark every level, and
   print the total. A level file error is printed instead. *)
fun runBenchmark () : unit =
  case loadLevels levelFilePath of
      Err msg => print (msg ^ "\n")
    | Ok lvls =>
        let
          val () = print ("\n" ^ padRight ("Level", 7) ^ padRight ("Name", 21) ^ padLeft ("Moves", 5)
                          ^ padLeft ("Explored", 10) ^ padLeft ("Time (ms)", 12) ^ "\n")
          val total = benchAll (lvls, 0.0)
        in
          print (padRight ("Total", 7) ^ padRight ("", 21) ^ padLeft ("", 5) ^ padLeft ("", 10)
                 ^ padLeft (fmtMs total, 12) ^ "\n")
        end

val _ = runBenchmark ();
val _ = OS.Process.exit OS.Process.success;
