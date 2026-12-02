"""Level loading and the static (unchanging) part of a level.

A Level holds only what never changes during play: the grid of walls,
floors, and targets, plus the starting positions. The moving parts
(player and boxes) live in the Game object (game.py), which copies the
start positions when a level is loaded.
"""

from pathlib import Path

# A position is (row, col), with (0, 0) at the top-left.
Pos = tuple[int, int]

# The shared level file, found relative to this source file so the
# program works no matter which directory it is started from.
DEFAULT_LEVEL_PATH: Path = Path(__file__).resolve().parent.parent / "levels" / "levels.txt"

WALL = "#"
FLOOR = " "
TARGET = "."

# Every legal grid character, mapped to (tile, has_box, has_player).
CELL_CHARS: dict[str, tuple[str, bool, bool]] = {
    "#": (WALL, False, False),
    " ": (FLOOR, False, False),
    ".": (TARGET, False, False),
    "$": (FLOOR, True, False),
    "*": (TARGET, True, False),
    "@": (FLOOR, False, True),
    "+": (TARGET, False, True),
}


class LevelError(Exception):
    """Raised for any problem reading or validating the level file."""


class Level:
    """One puzzle: its name, number, grid, targets, and start positions."""

    def __init__(self, number: int, name: str, grid: list[list[str]],
                 targets: set[Pos], start_player: Pos, start_boxes: set[Pos]) -> None:
        self.number: int = number              # 1-based
        self.name: str = name
        self.grid: list[list[str]] = grid      # only WALL, FLOOR, TARGET
        self.height: int = len(grid)
        self.width: int = len(grid[0])         # all rows are padded to this width
        self.targets: set[Pos] = targets
        self.start_player: Pos = start_player
        self.start_boxes: set[Pos] = start_boxes

    def tile_at(self, pos: Pos) -> str:
        """Return the tile at pos. Anything outside the grid counts as a wall."""
        row, col = pos
        if row < 0 or row >= self.height or col < 0 or col >= self.width:
            return WALL
        return self.grid[row][col]

    def is_wall(self, pos: Pos) -> bool:
        """True if pos is a wall (anything outside the grid counts as a wall)."""
        return self.tile_at(pos) == WALL

    def is_target(self, pos: Pos) -> bool:
        """True if pos is a target square."""
        return self.tile_at(pos) == TARGET

    def is_dead_corner(self, pos: Pos) -> bool:
        """True if a box at pos could never move again.

        A box is stuck when it is not on a target and has a wall above or
        below AND a wall to the left or right.
        """
        if self.is_target(pos):
            return False
        row, col = pos
        wall_vertical = self.is_wall((row - 1, col)) or self.is_wall((row + 1, col))
        wall_horizontal = self.is_wall((row, col - 1)) or self.is_wall((row, col + 1))
        return wall_vertical and wall_horizontal


def parse_level(number: int, name: str, rows: list[str]) -> Level:
    """Build and validate one Level from its grid rows.

    Checks run in a fixed order (same as the SML version), and the first failure
    raises a LevelError.
    """
    prefix = f"Level {number} ({name}): "

    grid: list[list[str]] = []
    targets: set[Pos] = set()
    boxes: set[Pos] = set()
    players: list[Pos] = []

    # Check 1: every character is legal. While scanning, record what we find.
    for r, row_text in enumerate(rows):
        grid_row: list[str] = []
        for c, ch in enumerate(row_text):
            if ch not in CELL_CHARS:
                raise LevelError(prefix + f"unexpected character '{ch}' at row {r}, column {c}")
            tile, has_box, has_player = CELL_CHARS[ch]
            grid_row.append(tile)
            if tile == TARGET:
                targets.add((r, c))
            if has_box:
                boxes.add((r, c))
            if has_player:
                players.append((r, c))
        grid.append(grid_row)

    # Check 2: at least one grid row.
    if len(grid) == 0:
        raise LevelError(prefix + "level has no grid rows")

    # Check 3: exactly one player.
    if len(players) != 1:
        raise LevelError(prefix + f"expected exactly one player, found {len(players)}")

    # Check 4: at least one box.
    if len(boxes) == 0:
        raise LevelError(prefix + "level has no boxes")

    # Check 5: boxes and targets balance.
    if len(boxes) != len(targets):
        raise LevelError(prefix + f"found {len(boxes)} boxes but {len(targets)} targets")

    # Pad short rows on the right with floor, in place, so the grid is rectangular.
    width = 0
    for grid_row in grid:
        if len(grid_row) > width:
            width = len(grid_row)
    for grid_row in grid:
        while len(grid_row) < width:
            grid_row.append(FLOOR)

    return Level(number, name, grid, targets, players[0], boxes)


def parse_levels(lines: list[str]) -> list[Level]:
    """Split raw file lines into levels at each ';' header, then parse each one.

    Lines may still carry '\\r' or '\\n' endings; they are stripped here.
    Blank lines are ignored everywhere. Returns an empty list if there
    are no levels (load_levels turns that into an error, since only it
    knows the file path).
    """
    names: list[str] = []
    row_groups: list[list[str]] = []

    line_number = 0
    for raw in lines:
        line_number += 1
        line = raw.rstrip("\r\n")        # keep trailing spaces: they are floor
        if line.strip() == "":
            continue
        if line.startswith(";"):
            names.append(line[1:].strip())
            row_groups.append([])
        elif len(names) == 0:
            raise LevelError(f"Line {line_number}: grid line found before any level name")
        else:
            row_groups[-1].append(line)

    levels: list[Level] = []
    for i in range(len(names)):
        levels.append(parse_level(i + 1, names[i], row_groups[i]))
    return levels


def load_levels(path: Path = DEFAULT_LEVEL_PATH) -> list[Level]:
    """Read the level file at path and return its levels. Raises LevelError."""
    try:
        with open(path, "r", encoding="utf-8") as f:
            lines = f.readlines()
    except OSError:
        raise LevelError(f"Could not open level file: {path}")

    levels = parse_levels(lines)
    if len(levels) == 0:
        raise LevelError(f"No levels found in {path}")
    return levels
