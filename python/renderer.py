"""Draws the whole screen for the current game.

render() clears the terminal and prints each line directly as it goes.
(The SML version instead builds the entire screen as one string and
returns it, keeping all printing in main.sml.)
"""

from game import Game
from level import WALL

ESC = "\x1b"
RESET = ESC + "[0m"
CLEAR_SCREEN = ESC + "[2J" + ESC + "[H"      # clear, then move the cursor to the top-left

# The seven ways a square can look.
CELL_WALL = ESC + "[44m" + "  " + RESET
CELL_FLOOR = "  "
CELL_TARGET = ESC + "[31m" + "()" + RESET
CELL_BOX = ESC + "[33m" + "[]" + RESET
CELL_BOX_ON_TARGET = ESC + "[1;32m" + "[]" + RESET
CELL_PLAYER = ESC + "[1;36m" + "@@" + RESET
CELL_PLAYER_ON_TARGET = ESC + "[1;36;41m" + "@@" + RESET

HELP_TEXT = """HOW TO PLAY
  Push every box ([]) onto a target (()). You can push one box at a time,
  and you can never pull. A box pushed into a corner is stuck for good.

COMMANDS
  w a s d   move up / left / down / right (e.g. "wwdd" moves several times)
  u         undo the last move
  r         restart this level
  n / p     next / previous level
  hint      show the next move of a solution
  solve     solve the level from here (animated)
  help      show this help
  q         quit"""

COMMANDS_TEXT = """Commands: w a s d = move   u = undo   r = restart   n/p = next/prev level
          hint   solve   help   q = quit"""


def cell_text(game: Game, row: int, col: int) -> str:
    """The two-character, colored drawing of one square."""
    pos = (row, col)
    on_target = game.level.is_target(pos)
    if game.level.tile_at(pos) == WALL:
        return CELL_WALL
    if pos == game.player:
        if on_target:
            return CELL_PLAYER_ON_TARGET
        return CELL_PLAYER
    if pos in game.boxes:
        if on_target:
            return CELL_BOX_ON_TARGET
        return CELL_BOX
    if on_target:
        return CELL_TARGET
    return CELL_FLOOR


def render(game: Game, show_help: bool = False) -> None:
    """Clear the screen and draw the header, board, legend, message, and commands."""
    print(CLEAR_SCREEN, end="")

    # Header.
    print("BOX LOGIC")
    print(f"Level {game.level.number} of {len(game.levels)}: {game.level.name}")
    if len(game.completed) == 0:
        completed_text = "none"
    else:
        numbers = []
        for number in sorted(game.completed):
            numbers.append(str(number))
        completed_text = " ".join(numbers)
    print(f"Moves: {game.moves}   Pushes: {game.pushes}   Completed: {completed_text}")
    print()

    # Board: indented 2 spaces, each square 2 characters wide.
    for row in range(game.level.height):
        line = "  "
        for col in range(game.level.width):
            line += cell_text(game, row, col)
        print(line)
    print()

    # Legend, using the same colored cells as the board.
    print(f"Legend: {CELL_PLAYER} you   {CELL_BOX} box   {CELL_TARGET} target   "
          f"(green {CELL_BOX_ON_TARGET} = box on target)")
    print()

    # Message line: "> message", or just ">" when there is no message.
    if game.message == "":
        print(">")
    else:
        print("> " + game.message)
    print()

    # Commands, or the help text in their place.
    if show_help:
        print(HELP_TEXT)
    else:
        print(COMMANDS_TEXT)
