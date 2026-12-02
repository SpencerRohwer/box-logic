"""Entry point: load the levels, then run the read-command / update / redraw loop.

Run from the repository root with:  python python/main.py
"""

import os
import sys
import time

from game import DIRECTION_NAMES, DIRECTIONS, Game
from level import LevelError, load_levels
from renderer import render
from solver import solve

ANIMATION_DELAY = 0.15      # seconds between frames of the solve animation

MSG_GOODBYE = "Thanks for playing Box Logic!"
MSG_SOLVING = "Solving..."
MSG_ALREADY_SOLVED = "Level already solved."
MSG_NO_SOLUTION = "No solution found from here within the search limit. Try undo (u) or restart (r)."

# Command kinds returned by parse_command (SML will use a datatype instead).
CMD_MOVE = "move"
CMD_UNDO = "undo"
CMD_RESTART = "restart"
CMD_NEXT = "next"
CMD_PREV = "prev"
CMD_HINT = "hint"
CMD_SOLVE = "solve"
CMD_HELP = "help"
CMD_QUIT = "quit"
CMD_NO_INPUT = "no input"
CMD_UNKNOWN = "unknown"

# Single-word commands and the kind each one means.
WORD_COMMANDS: dict[str, str] = {
    "u": CMD_UNDO,
    "r": CMD_RESTART,
    "n": CMD_NEXT,
    "p": CMD_PREV,
    "hint": CMD_HINT,
    "solve": CMD_SOLVE,
    "help": CMD_HELP,
    "q": CMD_QUIT,
}


def clean_input(line: str) -> str:
    """Trim surrounding whitespace (including \\r and \\n) and lowercase."""
    return line.strip().lower()


def parse_command(line: str) -> tuple[str, list[str]]:
    """Turn one input line into (command kind, list of moves). Moves are only used for CMD_MOVE."""
    text = clean_input(line)
    if text == "":
        return (CMD_NO_INPUT, [])
    if text in WORD_COMMANDS:
        return (WORD_COMMANDS[text], [])

    # A move list is a non-empty string made only of w, a, s, d.
    for ch in text:
        if ch not in DIRECTIONS:
            return (CMD_UNKNOWN, [])
    return (CMD_MOVE, list(text))


def run_solver(game: Game, kind: str) -> None:
    """Handle the hint and solve commands."""
    if game.is_solved():
        game.message = MSG_ALREADY_SOLVED
        return

    print(MSG_SOLVING)              # on its own line, so the user knows the search is running
    result = solve(game.level, game.player, game.boxes)

    if result.path is None:
        game.message = MSG_NO_SOLUTION
    elif kind == CMD_HINT:
        first = result.path[0]
        game.message = (f"Hint: move {DIRECTION_NAMES[first]} ({first}). "
                        f"Solution length: {len(result.path)} moves.")
    else:
        animate_solution(game, result.path)
        game.message = f"Solved in {len(result.path)} moves. Explored {result.explored} states."


def animate_solution(game: Game, path: list[str]) -> None:
    """Play the solution as real moves (counted and undoable), redrawing after each one."""
    for d in path:
        # move_sequence rather than move, so the win check and completed list
        # are updated exactly as for typed moves.
        game.move_sequence([d])
        render(game)
        time.sleep(ANIMATION_DELAY)


def run_game(game: Game) -> None:
    """The main loop: draw, read a command, update the game. Returns when the player quits."""
    show_help = False

    while True:
        render(game, show_help)
        show_help = False           # the help text replaces the commands for one redraw only

        try:
            line = input("Command: ")
        except EOFError:            # Ctrl+Z then Enter (Windows) or Ctrl+D: treat as quit
            line = "q"

        kind, moves = parse_command(line)

        if kind == CMD_QUIT:
            return
        elif kind == CMD_MOVE:
            game.move_sequence(moves)
        elif kind == CMD_UNDO:
            game.undo()
        elif kind == CMD_RESTART:
            game.restart()
        elif kind == CMD_NEXT:
            game.next_level()
        elif kind == CMD_PREV:
            game.prev_level()
        elif kind == CMD_HINT or kind == CMD_SOLVE:
            run_solver(game, kind)
        elif kind == CMD_HELP:
            game.message = ""
            show_help = True
        elif kind == CMD_NO_INPUT:
            game.message = ""
        else:
            game.message = f"Unknown command: {clean_input(line)}. Type help for commands."


def main() -> None:
    """Load the levels and run the game loop until the player quits."""
    os.system("")           # turns on ANSI colors in older Windows consoles

    try:
        levels = load_levels()
    except LevelError as error:
        print(error)
        sys.exit(1)

    game = Game(levels)
    try:
        run_game(game)
    except KeyboardInterrupt:
        # Ctrl+C anywhere (at the prompt, during a search, or mid-animation)
        # is treated like q. One try here covers the whole game.
        pass
    print("\n" + MSG_GOODBYE)


if __name__ == "__main__":
    main()
