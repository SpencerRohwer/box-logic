(* util.sml
   Small general-purpose helpers: string cleanup, position lists, numbers.
   None of these know anything about the game rules. *)

(* ----- strings ----- *)

(* Drop whitespace characters from the front of a char list. *)
fun dropLeadingSpace (cs : char list) : char list =
  case cs of
      [] => []
    | c :: rest => if Char.isSpace c then dropLeadingSpace rest else cs

(* Remove whitespace (spaces, tabs, \r, \n) from both ends.
   Trick: drop from the front, reverse, drop from the (new) front,
   and reverse back. *)
fun trim (s : string) : string =
  String.implode (List.rev (dropLeadingSpace (List.rev (dropLeadingSpace (String.explode s)))))

(* String.map applies a char -> char function to every character. *)
fun toLower (s : string) : string = String.map Char.toLower s

(* Remove only the line ending ("\n", and "\r" from Windows files) from
   the end of a line. Unlike trim, trailing SPACES are kept, because in a
   level grid they are floor squares. *)
fun dropLineEndChars (cs : char list) : char list =
  case cs of
      [] => []
    | c :: rest => if c = #"\n" orelse c = #"\r" then dropLineEndChars rest else cs

(* Remove the line ending from the end of s: reverse the characters,
   drop line-end characters from the (new) front, and reverse back. *)
fun stripLineEnding (s : string) : string =
  String.implode (List.rev (dropLineEndChars (List.rev (String.explode s))))

(* Join strings with sep between them: joinWith (" ", ["1", "2"]) = "1 2". *)
fun joinWith (sep : string, parts : string list) : string = String.concatWith sep parts

(* s repeated n times (used to pad text with spaces). *)
fun repeatString (s : string, n : int) : string =
  if n <= 0 then "" else s ^ repeatString (s, n - 1)

(* ----- positions ----- *)

(* Add a step (dr, dc) to a position (r, c). *)
fun addPos ((r, c) : pos, (dr, dc) : pos) : pos = (r + dr, c + dc)

(* Order positions by row, then by column. Int.compare returns LESS,
   EQUAL, or GREATER (the Basis type "order"). *)
fun comparePos ((r1, c1) : pos, (r2, c2) : pos) : order =
  case Int.compare (r1, r2) of
      EQUAL => Int.compare (c1, c2)
    | other => other

(* Insert a position into a sorted list, keeping it sorted. *)
fun insertPos (p : pos, ps : pos list) : pos list =
  case ps of
      [] => [p]
    | q :: rest =>
        (case comparePos (p, q) of
             GREATER => q :: insertPos (p, rest)
           | LESS => p :: ps
           | EQUAL => p :: ps)

(* Insertion sort. foldl calls insertPos (p, acc) for each p in turn,
   starting from the empty list. *)
fun sortPositions (ps : pos list) : pos list = foldl insertPos [] ps

(* Remove the first occurrence of p (if any). *)
fun removePos (p : pos, ps : pos list) : pos list =
  case ps of
      [] => []
    | q :: rest => if q = p then rest else q :: removePos (p, rest)

(* ----- numbers ----- *)

(* Insert into a sorted int list without creating duplicates
   (used for the list of completed levels). *)
fun insertInt (n : int, ns : int list) : int list =
  case ns of
      [] => [n]
    | m :: rest =>
        if n = m then ns
        else if n < m then n :: ns
        else m :: insertInt (n, rest)

(* The integers lo, lo+1, ..., hi-1 (empty if lo >= hi).
   Used to loop over rows and columns when drawing. *)
fun intRange (lo : int, hi : int) : int list =
  if lo >= hi then [] else lo :: intRange (lo + 1, hi)
