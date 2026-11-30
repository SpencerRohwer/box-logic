(* run.sml
   Start the game. From the repository root:
       sml sml/run.sml
   SML/NJ prints the type of every declaration while loading; that
   scrolls past before the game clears the screen, and is harmless. *)

use "sml/load.sml";

val _ = main ();

(* Exit SML/NJ when the game ends, instead of dropping to its prompt. *)
val _ = OS.Process.exit OS.Process.success;
