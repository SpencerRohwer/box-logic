# Box Logic: One Puzzle Game in Python and Standard ML

**Course:** Analysis of Programming Languages
**Name:** Spencer Rohwer

---

## 1. Introduction

As my term project, I have built a game in two difference languages. Box Logic is a turn-based box-pushing puzzle game that runs in the terminal. The first language that I wrote it in was Python, and I intentionally used an imperative style with OOP. After that, I recreated it in Standard ML (SML/NJ), to see how a functional language would compare in the same project. This exercise of comparison gave me a great look at the strengths and weaknesses of both programming paradigms.

To make the comparison fair, I kept as much of the program the same as possible, between the two languages. Before writing code, extensive time was taken detailing the design and rules of the game, including printed messages, screen layout, level file format, and a solver/hint system. The result is that both versions read the same level file, are tested against the same expected results, and were used with nearly the same scripted input for manual testing. But while these two programs behave identically, the process to achieve that behavior was very different. This paper aims to summarize my project, show differences of design, and discuss the advantages that those designs had in development.

## 2. Project Summary

The game takes place on a grid of walls, floor squares, and target squares. The player moves one square at a time (up, down, left, or right) and can push a box by walking into it, but only if the square behind the box is open. Two boxes can't be pushed at once, and boxes can never be pulled. A level is solved once every box is on a target.

There are ten levels, increasing in difficulty. The player types commands at a prompt: `w`, `a`, `s`, and `d` move (and can be combined, so `wwdd` moves four times), `u` undoes one move, `r` restarts the level, `n` and `p` change levels, and `help` shows the instructions. After every command, the screen is redrawn with ANSI colors, showing details like the level name, move and push counters, the completed levels, and a message line. The game also warns the player when a box has been pushed into a corner it can never leave.

The most interesting feature to me is the automatic solver. The `hint` command shows the next move of a shortest solution from the current position, and `solve` animates the whole solution one move at a time. The solver uses a breadth-first search. Each search state is the player's position plus the sorted list of box positions, and the search explores every position one move away, then two moves away, and so on, so the first solution it finds is a shortest one in moves. It skips any move that pushes a box into a dead corner, and it fails after 200,000 states.

Both versions also have automated tests (65 in Python using `unittest`, 91 in SML using a small runner I wrote) and a benchmark that times the solver on every level. I also wrote a manual test checklist of about 80 in-game checks for expected behavior and edge cases, and ran it against both versions. 

## 3. Two Designs for the Same Program

The two versions have the same features, but their internal structure ended up very different. Here are some examples of how various parts of the project were handled differently in each language:

| Concern | Python | Standard ML |
|---|---|---|
| Game state | one `Game` object, changed in place by its methods | an immutable `game` record; every command returns a new one |
| Main loop | `while True:` loop | a tail-recursive `gameLoop` that calls itself with the next game |
| Movement rules | `Game.move` changes the game; the solver has its own copy in `next_state` | one pure `tryMove` that returns the result, used by both the game and the solver |
| Undo | records `(direction, pushed)` and runs the move backwards | keeps snapshots of earlier states and restores the most recent one |
| Directions, commands, results | strings and named constants | datatypes such as `Moved of state \| Pushed of state \| Blocked` |
| Errors | exceptions (`LevelError`) and `None` | a `result` type (`Ok` or `Err`) and `option`; no exceptions |
| Solver data structures | built-in `set`, `dict`, and `deque` | a binary search tree and a two-list queue that I wrote |
| Output | `render` prints the screen directly | `render` returns the screen as a string; only `main.sml` prints |

In Python, my intention to use OOP meant the natural design was a `Level` class for the parts of a puzzle that never change, and a `Game` class that holds the changing state and modifies it. In SML, data and functions are completely separate, so the types are plain records and datatypes, and every function takes values and returns new values. Almost all of the SML program is "pure", meaning functions only compute results and never print, read, or change anything. Reading the level file and the keyboard, printing, and pausing all happen in two places at the edges of the program.

## 4. Advantages of Standard ML

### 4.1 One set of rules for both the game and the solver.

The most obvious advantage for SML was code reuse. In Python, `Game.move` changes the game in place, which works great for the game and terribly for the solver, because the solver has to try thousands of moves without making any of them. So the Python solver has its own function, `next_state`, which repeats about 20 lines of movement rules but builds a new state instead of changing anything. Nothing guarantees that the two copies agree, except while testing.

In SML, nothing can be changed anyway, so the single `tryMove` function simply returns what a move would do. The game keeps the new state, and the solver explores it. I didn't have to do much designing for this reuse since it came natural with the functional style.

### 4.2 The compiler checks that every case is handled.

SML's datatypes let me describe the program's data more precisely than Python's strings. A move result is `Moved of state | Pushed of state | Blocked`, so a successful move always carries its new state and a blocked move never does. In Python, `next_state` returns a pair of a result string and a state that is `None` exactly when the result is `"blocked"`. Python's type hints can't easily express that connection, and Python doesn't enforce hints to begin with, so the solver ends up checking both just in case.

Even more importantly, the compiler warns when a `case` doesn't cover every possibility. As an example, it made me write a case for an empty solution path in the hint command, even though I knew that could never happen because the code checks for an already-solved level first. Python's version simply uses `path[0]`, which would crash if that assumption were ever wrong. Similarly, the SML command dispatcher has to list every command, including ones handled elsewhere, so adding a new command would produce a warning until it is handled. Python's `if/elif` chain would just silently ignore it. Even in cases where something is almost guaranteed to not happen, it is nice that SML forces that option to be safe if it ever did.

### 4.3 Immutability made undo simpler and removed a whole class of bugs.

Undo in Python has to run the last move backwards. If the action was a push, it would have to move the box back, then step the player in the opposite direction and lower the counters. That code has to mirror `move` exactly. In SML, undo just takes the most recent snapshot from the history list.

At first I expected that saving a copy of the state on every move would waste memory, but it doesn't, because nothing is actually copied. Since values never change, the new state can safely share most of its data with the old one.

Immutability also removed a bug that I had to deal with in Python. When loading a level, the game must copy the level's starting box positions with `set(...)` in the Python version. Without that copy, the game and the level share the same set object, so every push would change the level's starting layout and break the restart functionality. Python raised no error for this, causing development issues and time lost to debugging. In SML, the same line without a copy is completely safe, because the list can never change.

### 4.4 Pure functions were easy to test.

Since almost every SML function is pure, most tests are a single comparison. For example, one test checks that pushing right from the starting position of a test board gives exactly `Pushed { player = (2, 3), boxes = [(2, 4), (2, 5)] }`. To test a game session, I used a short helper that feeds typed lines through the real command parser with `foldl`, so the tests read like someone playing. The SML `render` function returns the screen as a string instead of printing it, which is what made an exact character comparison to my expected output easy. Python's `render` prints as it goes, so I could really only check it by running the program.

### 4.5 Mistakes were caught before the program ran.

Every mistake I made while writing the SML core was caught by the compiler before running any code. Some quick examples were using `before` as a variable name (it is a built-in operator), forgetting to load a file, and writing the file-error exception as `Io` instead of `IO.Io`. Once the code compiled, every test passed on the first run. To be fair, the Python solver also matched the expected results on its first run, but in Python the only safety net was running the tests. In SML, a large group of mistakes couldn't make it beyond compilation.

## 5. Advantages of Python

### 5.1 Built-in data structures.

When making the solver, I needed a set of visited states and a first-in-first-out queue. In Python, it was as simple as one line each. A built-in `set`, and a `deque` from the standard library was immediately working. The SML Basis Library seems like it might have comparable alternatives, but after extensive research and a feeling that I still wasn't sure of how those options would really function, I ended up manually writing both. The visited set is a binary search tree, with a comparison function for states, in a 48-line file. The queue ended up being more difficult than I expected, because SML lists are fast to change at the front but slow at the back, and a queue needs both. While researching this problem, I found a standard functional answer from Chris Okasaki's *Purely Functional Data Structures.* It stated to keep two lists, one for the front of the queue and one for the back in reverse order, and only reverse the back list when the front runs out. Each item is reversed at most once, so each operation ended up being decently fast on average. It was an interesting technique to learn, but Python gave me the same thing without anywhere near the amount of extra leg work.

### 5.2 Updates and errors take less code.

Python updates are short. Changing the message is `self.message = msg`. SML has no easy process for "copy this record but change one field", so each change rebuilds the whole nine-field game record. I eventually wrote helper functions like `setMessage` to keep that manageable. Error handling was a similar frustration. In Python, `raise LevelError(...)` jumps straight out of every function to the `except` in `main`. In SML, every function between the error and `main` has to pass it along by hand with `Err e => Err e`. The upside is that every function's type says whether it can fail, but the cost does add up. Even though SML needed no second copy of the movement rules, looking at the code the SML program is about noticeably longer in line count than the Python version.

### 5.3 A bigger ecosystem with better platform support.

My original idea for this project included using a GUI for the display, rather than a drawing in the terminal. I dropped it during planning once I realized that SML has no simple way to build one, while Python ships with `tkinter`. Both versions now use the terminal so that the comparison stays fair, but the two would have looked very different otherwise.

Smaller platform problems showed up during development too. Python catches Ctrl+C as an ordinary `KeyboardInterrupt` exception, so one `try` block lets the user quit the game at any point, just as if they had used the standard quit command. In SML/NJ, I learned the hard way that Ctrl+C prints `uncaught exception Interrupt`, and handling it would need advanced, implementation-specific features. In the end, I decided that fixing that issue would be far outside my current ability with SML, so it remains one of the few functional differences between the two programs. Additionally, Python can also find the level file relative to its own script, while the SML version has to be started from the repository root. Python also comes with `unittest`, and the popular tool pytest can run those tests unchanged, while for SML I wrote my own small test runner.

The most surprising platform problem was the solve animation. During manual testing, the SML version jumped straight from the first board to the solved board without showing the animation. After timing it, I found that on Windows, SML/NJ's `OS.Process.sleep` doesn't actually wait: a requested 0.15-second pause took 0 milliseconds, and even a 2-second pause took about 15 milliseconds. I replaced it with a loop that keeps checking a timer until enough time has passed. Python's `time.sleep` worked correctly from the start. No type system could have caught this, because the function had exactly the type that I expected. The only way to find it was to watch the program run, realize something was wrong, and then try to locate what was broken amongst the code that was considered compiler-correct.

### 5.4 Readability and ease of change

The final advantage for Python is slightly more subjective, but one that I will be honest about in my experience. As the SML code grew, I found it noticeably harder to read, compared to the Python version. Python code is what I consider to be minimal. There is no type information on every line, only hints where they help, and I found that easier to trace. In SML, I wrote type annotations on almost every function. They aren't strictly required, but SML/NJ gives an "unresolved flex record" error for record parameters without them, and a warning about equality when it can't tell what is being compared. Combined with nested `case` expressions that need careful parentheses, longer functions took me more effort to follow. To be fair, I have spent years writing Python and much less time with SML, so some of this is just experience. Still, I found myself needing constant checks on SML's syntax, getting very lost in my own code, and having to re-read chunks of code during debugging to make sure it was doing what I thought it should be doing. It's simply a lot of small things that I never had issues with in Python.

For the similar reasons, I think Python would be easier to maintain and especially to extend. Not only do I personally find it more readable, if I wanted to add a graphical interface, sound, or a level editor, Python has well-known libraries for all of them. I could probably do some of the same things in SML with more experience, but in Python it all seems far more accessible from the start.

## 6. Benchmark Results

The benchmark for this project uses the solver to get information on each program's results, and I think it shows some interesting comparisons between each version's results. Both benchmarks solve every level from its starting position three times and keep the fastest time, and these are the results from my final run, on the same computer.

| Level | Name | Moves | Explored | Python (ms) | SML (ms) |
|---|---|---|---|---|---|
| 1 | First Push | 2 | 13 | 0.0 | 0.0 |
| 2 | Around the Corner | 7 | 159 | 0.2 | 0.0 |
| 3 | Side by Side | 10 | 376 | 0.6 | 0.0 |
| 4 | Switchback | 14 | 461 | 0.8 | 0.5 |
| 5 | The Hallway | 28 | 1,155 | 2.3 | 0.5 |
| 6 | Storage Room | 70 | 4,076 | 8.8 | 6.4 |
| 7 | Tight Quarters | 16 | 3,992 | 8.8 | 5.6 |
| 8 | Loading Dock | 23 | 6,700 | 15.4 | 10.9 |
| 9 | Crossroads | 25 | 8,995 | 21.4 | 16.7 |
| 10 | Final Exam | 45 | 86,161 | 274.5 | 336.8 |
| | **Total** | | | **332.8** | **377.5** |

The Moves and Explored columns are identical in both versions, which confirms that both solvers do exactly the same work. The more interesting comparisons are how long each language's solver took. On levels 1 through 9, SML was faster, about 41 ms in total compared with 58 ms for Python, which makes sense because of the differences between a compiled and interpreted language. On level 10, which explores far more states than the others, SML was about 23% slower.

My best explanation to that is that the simple data structures I wrote start to cost more as the search grows. My binary search tree isn't balanced, so a lookup may need many comparisons between states, each comparing the player and then the box lists. Python's `set` is a hash table and usually finds a state in one step. The SML grid is also a list of lists, and every square lookup walks through those lists from the start. I haven't measured these effects separately, so this is a hypothesis at best. Either way, both versions solve every level in under half a second, so I didn't spend time trying to optimize anything. I did find it encouraging that a purely functional version with hand-written data structures performs in the same range as Python with its optimized built-ins.

## 7. My Main Takeaways.

The most surprising result of the whole project was that there weren't any big surprises. I expected to see noticeably different behavior between the two languages, and instead I ended up with two programs that produce the same screens for the same input. Planning pays off, and I think the main reason I didn't encounter more surprises is the detailed design I wrote up front. Because the solver algorithm was nailed down first, the expected explored counts worked as a very precise test to see if either program was doing something slightly different from the other.

Writing the SML version also changed how I thought about state. In Python, it was easy to keep a temporary flag in a local variable, such as whether to show the help screen on the next redraw. In SML, there are no variables that can change, so everything the next turn needs has to be part of the game value passed to the next call. That made the state of the program completely explicit, which was annoying at first but made it easier to know exactly what each function depends on. The Python version already used one small piece of this idea in specific spots, but wasn't a central idea in most of the code. In SML, that pattern was not a choice but the way the whole program had to be built.

Lastly, both an imperative style and a function style of programming can benefit from good testing. In both cases, setting up tests based on expected output save me more time that I think I know. And on the other side of the same coin, the sleep bug taught me that neither a strong type system nor a large set of automated tests replaces actually using the program. My simple list of manual tests proved to be invaluable in catching issues at all stages of development, and regardless of the language being used.

## 8. Conclusion

Building Box Logic showed me that each paradigm is strongest in different parts of the same program. The functional style of SML was best in the core logic such as the movement rules, the solver, and the undo history. In those parts, immutability and pattern matching made the code shorter, safer, and easier to test, and the compiler caught mistakes before they could become bugs. Python was best everywhere the program touches the outside world: input, output, timing, the operating system, and libraries. In those areas, Python's built-in data structures, exceptions, and large ecosystem made the work faster and easier to read.

If I started a similar project again, I would probably write it in Python, mainly because of its libraries, built-in tools, ease of state-handling, natural testing framework, and because I find it easier to read and extend. But I would take the most useful lesson from SML with me, which is to keep the rules of the program in pure functions that return new values instead of changing old ones when possible, and keep input and output at the edges. This project showed me that while SML made me use it everywhere, that design isn't unique to a functional language and can be applied in other paradigms of programming.
