(* queue.sml
   A functional first-in, first-out (FIFO) queue, made of two lists.

   SML lists are cheap to use at the FRONT (x :: xs takes constant
   time) but expensive at the back (xs @ [x] copies the whole list). A
   queue needs both ends: we add at the back and remove from the front.
   The trick is to keep two lists:

     front : items to remove next, in order
     back  : items added recently, in REVERSE order (newest first)

   enqueue puts the new item on the front of "back" (cheap). dequeue
   takes from "front" (cheap). Only when front runs out do we reverse
   "back" once to become the new front. Each item is reversed at most
   once, so on average every operation takes constant time.

   Example: enqueue 1, 2, 3 gives ([], [3, 2, 1]). The first dequeue
   reverses: ([1, 2, 3], []), then returns 1, leaving ([2, 3], []). *)

(* A queue with nothing in it: both lists empty. 'a means the queue can
   hold any type of item, like a generic type in other languages. *)
val emptyQueue : 'a queue = ([], [])

(* Add x at the back: put it on the front of the reversed back list. *)
fun enqueue (x : 'a, (front, back) : 'a queue) : 'a queue = (front, x :: back)

(* NONE if the queue is empty; otherwise SOME (oldest item, rest of queue). *)
fun dequeue (q : 'a queue) : ('a * 'a queue) option =
  case q of
      ([], []) => NONE
    | ([], back) => dequeue (List.rev back, [])
    | (x :: front, back) => SOME (x, (front, back))
