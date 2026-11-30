(* load.sml
   Loads every source file, in dependency order. Each file may only use
   names defined in the files above it. Run everything from the
   repository root, because these paths are relative to it. *)

use "sml/types.sml";
use "sml/util.sml";
use "sml/level.sml";
use "sml/logic.sml";
use "sml/queue.sml";
use "sml/stateset.sml";
use "sml/solver.sml";
use "sml/game.sml";
use "sml/render.sml";      (* after game.sml: it uses currentLevel *)
use "sml/main.sml";
