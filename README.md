# Box Logic

**Course:** Analysis of Programming Languages
**Name:** Spencer Rohwer

Box Logic is a turn-based box-pushing puzzle game that runs in the terminal. You push boxes around a warehouse until every box is on a target. The game has ten levels, undo, restart, level navigation, a stuck-box warning, and a breadth-first-search solver that can give a one-move hint or solve the level for you from wherever you are.

The game is implemented twice, to compare two programming paradigms:

| | Python | Standard ML |
|---|---|---|
| Style | Imperative and object-oriented: classes, mutable state, loops, exceptions | Purely functional: immutable values, recursion, datatypes, pattern matching |
| Tools | Python 3.10 or newer, standard library only | SML/NJ, Basis Library only |
| Visited set in the solver | built-in `set` | hand-written binary search tree |
| Queue in the solver | `collections.deque` | hand-written two-list functional queue |

Both versions read the same level file, print the same messages, draw the same screen, and produce identical solver results. The paper comparing the two implementations is in `PAPER.md`.

---

## Requirements

- **Python 3.10 or newer.** No packages need to be installed.
- **SML/NJ** (Standard ML of New Jersey), with the `sml` command on your PATH.
- **A terminal that supports ANSI colors**, such as Windows Terminal, the VS Code integrated terminal, or any macOS or Linux terminal.

It was developed and tested on Windows 11 with Python 3.14 and SML/NJ 110.99.9.

---

## How to run

Run every command from the repository root (the folder that contains this README).

| Task | Python | SML |
|---|---|---|
| Play the game | `python python/main.py` | `sml sml/run.sml` |
| Run the tests | `python -m unittest discover -s python/tests -t python -v` | `sml sml/tests.sml` |
| Run the benchmark | `python python/benchmark.py` | `sml sml/benchmark.sml` |

Notes:

- On some systems, the Python command is `python3` instead of `python`.
- The SML version opens `levels/levels.txt` relative to the current directory, so it must be started from the repository root. The Python version finds the level file relative to its own location and works from any directory.
- When SML/NJ loads the source files, it prints the type of every declaration. This is normal SML/NJ behavior. The game clears the screen when it starts, and the tests and benchmark print their results at the end.

---

## How to play

Type a command and press Enter. Commands are not case-sensitive.

| Command | Effect |
|---|---|
| `w` `a` `s` `d` | Move up, left, down, or right |
| `wwdd` (any string of `w`, `a`, `s` and `d`) | Make several moves in a row. Stops at the first blocked move, or as soon as the level is solved. |
| `u` | Undo one move |
| `r` | Restart the level |
| `n` / `p` | Go to the next or previous level |
| `hint` | Show the next move of a shortest solution from the current position |
| `solve` | Solve the level from the current position, with an animation |
| `help` | Show the help text |
| `q` | Quit |

### Rules

- The player moves one square at a time and cannot walk through walls.
- Walking into a box pushes it one square, but only if the square beyond it is empty floor or an empty target. You can only push one box at a time, and you can never pull a box.
- A level is solved when every box is on a target.
- A box pushed into a corner can never move again. The game warns you when this happens, so you can undo or restart.
- **Moves** counts every successful step. **Pushes** counts the steps that moved a box. Undo restores both counts.
- All ten levels are available from the start. Changing levels resets the new level, but your list of completed levels is kept until you quit.

### The screen

```
BOX LOGIC
Level 3 of 10: Side by Side
Moves: 12   Pushes: 3   Completed: 1 2

  ################
  ##            ##
  ##  [][]  @@  ##
  ##            ##
  ##  ()()      ##
  ################

Legend: @@ you   [] box   () target   (green [] = box on target)

> Blocked!

Commands: w a s d = move   u = undo   r = restart   n/p = next/prev level
          hint   solve   help   q = quit
Command:
```

In the terminal, walls are blue blocks, targets are red, boxes are yellow (green once they are on a target), and the player is cyan. The `>` line shows the result of your last command.

---

## Levels

All levels are in `levels/levels.txt`, which both versions share. Each level starts with a line beginning with `;` followed by the level's name, and then the rows of the grid:

```
; First Push
#######
# @$ .#
#######
```

| Character | Meaning |
|---|---|
| `#` | Wall |
| (space) | Floor |
| `.` | Target |
| `$` | Box |
| `*` | Box on a target |
| `@` | Player |
| `+` | Player on a target |

Blank lines are ignored, and shorter rows are padded with floor. Each level must have exactly one player, at least one box, and the same number of boxes as targets. If the file has a problem, both versions print an error naming the level and the problem, and then exit.

To add a level, add it to the end of the file using the format above.

---

## The solver

The `hint` and `solve` commands use a breadth-first search over game states. A state is the player's position plus the sorted positions of the boxes. Because the search explores positions in order of distance, the first solution it finds uses the fewest possible moves. To keep the search small, it skips any push that leaves a box stuck in a corner, and it stops after 200,000 states.

Both versions try directions in the same order (up, down, left, right) and count states the same way. This means they must find the same solution and explore the same number of states on every level. The tests in both languages check these expected results:

| # | Level | Boxes | Shortest solution (moves) | States explored |
|---|---|---|---|---|
| 1 | First Push | 1 | 2 | 13 |
| 2 | Around the Corner | 1 | 7 | 159 |
| 3 | Side by Side | 2 | 10 | 376 |
| 4 | Switchback | 3 | 14 | 461 |
| 5 | The Hallway | 2 | 28 | 1,155 |
| 6 | Storage Room | 2 | 70 | 4,076 |
| 7 | Tight Quarters | 3 | 16 | 3,992 |
| 8 | Loading Dock | 3 | 23 | 6,700 |
| 9 | Crossroads | 3 | 25 | 8,995 |
| 10 | Final Exam | 4 | 45 | 86,161 |

---

## Tests and benchmark

**Tests.** The Python version has 65 `unittest` tests. The SML version has 91 checks, run by `sml/tests.sml`. Both cover level parsing and validation, movement and pushing, undo and restart, the stuck-box check, command handling, and the solver results in the table above. At the time of writing, every test passes in both versions.

**Benchmark.** Each benchmark solves every level from its starting position three times and reports the fastest time for each level, along with the solution length and the number of states explored. On my computer, the totals for all ten levels were about 333 ms in Python and 378 ms in SML. SML was faster on levels 1 to 9, and Python was faster on level 10, the largest search. Times will vary from computer to computer, but the Moves and Explored columns should always match the table above.

---

## Documentation

**Python.** HTML API documentation for the Python version is in `python_docs/`. Open `python_docs/index.html` in any web browser; no server is needed. It was generated by [pdoc](https://pdoc.dev) from the docstrings and type hints in the code. pdoc is only needed to rebuild the documentation, not to run the game. To rebuild it after changing the code, run this from the repository root:

```
pip install pdoc
python -m pdoc -o python_docs python/main.py python/game.py python/level.py python/solver.py python/renderer.py python/benchmark.py
```

**Standard ML.** SML has no widely used documentation generator like pdoc. Python docstrings are attached to the functions they describe, but SML comments are ignored by the compiler and attached to nothing, so a tool cannot reliably tell which code a comment documents. The SML version is instead documented with detailed comments in every source file: each file begins with a summary of its purpose, and each function has a comment explaining what it does and why.

---

## Project layout

```
README.md            this file
PAPER.md             the paper comparing the two implementations
PROPOSAL.md          the original project proposal
levels/
  levels.txt         the ten levels, shared by both versions
python/
  main.py            entry point and game loop (keyboard input, screen output)
  level.py           Level class, level file parsing and validation
  game.py            Game class: all mutable game state, moves, undo
  solver.py          breadth-first-search solver
  renderer.py        draws the screen as text with ANSI colors
  benchmark.py       times the solver on every level
  tests/             unittest test files for levels, game, and solver
python_docs/         generated HTML documentation for the Python version (open index.html)
sml/
  types.sml          all type and datatype definitions
  util.sml           small helpers (trimming, lowercasing, sorting, joining)
  level.sml          level file parsing, validation, and loading
  logic.sml          pure game rules shared by the game and the solver
  queue.sml          functional FIFO queue (two lists)
  stateset.sml       binary search tree of visited states
  solver.sml         breadth-first-search solver
  render.sml         builds the screen as a string
  game.sml           command parsing and game-state transitions
  main.sml           game loop (all keyboard and screen I/O)
  load.sml           loads every file above in order
  run.sml            loads everything and starts the game
  tests.sml          test runner
  benchmark.sml      times the solver on every level
```

In the SML version, every file is loaded with `use` into one top-level environment, in the order given in `load.sml`, so each file can only use names defined in the files before it.
