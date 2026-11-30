# Project Proposal: Box Logic

**Course:** Analysis of Programming Languages
**Name:** Spencer Rohwer
**Languages:** Python (first implementation), Standard ML (second implementation)

---

## Summary

*Box Logic* is a turn-based, terminal-based puzzle game in which the player pushes boxes around a warehouse floor plan until every box rests on a target square. The game includes ten hand-designed levels, full undo, level navigation, a stuck-box warning, and an **automatic solver** that can either give the player a single-move hint or find and animate a complete solution from the player's current position.

The game will be implemented twice: first in **Python**, written in a deliberately imperative, object-oriented style, and then in **Standard ML (SML/NJ)**, written in a purely functional style. Both versions will share the same rules, the same level file, and the same terminal display, so that differences between the two programs reflect differences between the languages and paradigms rather than differences in features.

## Rules of the Game

- The board is a grid of walls, floor squares, and target squares. One player and one or more boxes sit on the board; there are always exactly as many boxes as targets.
- The player moves one square at a time (up, down, left, or right) and cannot walk through walls.
- Walking into a box pushes it one square, but only if the square beyond it is open. Two boxes cannot be pushed at once, and boxes can never be pulled.
- The level is solved when every box is on a target. A box pushed into a corner can never be recovered, so the player must think ahead or use undo.

## Features

| Feature | Description |
|---|---|
| Terminal display | Colored board, redrawn after every command, with level name, move and push counters, completed levels, and a message line |
| Movement | `w`/`a`/`s`/`d`, including multi-move strings such as `wwdd` |
| Undo / restart | Undo one step at a time back to the start; restart the level |
| Level navigation | Ten levels of increasing difficulty, loaded from a shared text file |
| Stuck-box warning | Warns the player when a box has been pushed into a corner it can never leave |
| Hint | Runs the solver from the current position and shows the next move |
| Solve | Runs the solver and animates the full solution step by step |
| Tests and benchmark | Automated tests in both languages and a timing comparison of the two solvers |

The solver will use breadth-first search over game states, with dead-corner pruning and a configurable search limit, so it always finds a shortest solution (in moves) when one exists within the limit.

## Project Value for Learning

The project is moderately simple but touches a broad range of programming concepts, and require different strengths from each language in various parts:

- **State and mutation.** Python models the game as a mutable object that is changed in place. SML will represent each game state as an immutable value and will likely thread it through a recursive game loop.
- **Undo.** In Python, undo requires recording and reversing each move. In SML, undo falls out naturally from immutability if the game simply keeps a list of earlier states.
- **Data modeling.** Python relies on classes, strings, and conditionals. SML will use datatypes and pattern matching.
- **Error handling and missing values.** Python uses exceptions and `None`. SML uses the `option` type and a small result datatype that force the caller to handle every case.
- **Data structures and performance.** Python's built-in `set`, `dict`, and `deque` will make the solver simple to use. In SML, the solver won't have a simple queue structure to utilize, so a more creative solution may be needed.
- **Input/output and side effects.** Python can print from anywhere; the SML version will keep input and output at the edges of the program, with pure functions only being used for game logic and rendering.
- **Library support.** If possible, a GUI can be utilized for display. While readily available in Python, SML's GUI capability will require research.
