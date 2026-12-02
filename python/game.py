"""The Game class: all of the mutable state of a play session.

A single Game object is created at startup and changed in place by every
command: the player moves, boxes move, counters go up and down, and the
history list grows and shrinks. This is the deliberately imperative,
object-oriented half of the comparison.
"""

from level import Level, Pos

# Directions are plain one-letter strings (the key the player types).
DIRECTIONS: dict[str, tuple[int, int]] = {"w": (-1, 0), "s": (1, 0), "a": (0, -1), "d": (0, 1)}
DIRECTION_ORDER: list[str] = ["w", "s", "a", "d"]          # Up, Down, Left, Right
DIRECTION_NAMES: dict[str, str] = {"w": "up", "s": "down", "a": "left", "d": "right"}

# Results of a single move, as string constants (SML will use a datatype).
MOVED, PUSHED, BLOCKED = "moved", "pushed", "blocked"

# Message strings that the Game itself sets (identical in the SML version).
MSG_WELCOME = "Welcome to Box Logic! Push every box onto a target. Type help for commands."
MSG_BLOCKED = "Blocked!"
MSG_STUCK = "Warning: a box is stuck in a corner. Undo (u) or restart (r)."
MSG_NOTHING_TO_UNDO = "Nothing to undo."
MSG_RESTARTED = "Level restarted."
MSG_LAST_LEVEL = "This is the last level."
MSG_FIRST_LEVEL = "This is the first level."


class Game:
    """The current level, the positions of everything on it, and the session progress."""

    def __init__(self, levels: list[Level]) -> None:
        self.levels: list[Level] = levels
        self.completed: set[int] = set()            # 1-based level numbers; lasts all session
        # load_level fills in every per-level attribute below.
        self.index: int = 0
        self.level: Level = levels[0]
        self.player: Pos = (0, 0)
        self.boxes: set[Pos] = set()
        self.history: list[tuple[str, bool]] = []   # (direction, pushed) per successful step
        self.moves: int = 0
        self.pushes: int = 0
        self.load_level(0)
        self.message: str = MSG_WELCOME

    # ----- level management -------------------------------------------------

    def load_level(self, index: int) -> None:
        """Reset everything about the current level to its start. Does not set the message."""
        self.index = index
        self.level = self.levels[index]
        self.player = self.level.start_player
        # Copy the set! If we used start_boxes directly, moving a box would
        # also change the level's start positions, and restart would break.
        self.boxes = set(self.level.start_boxes)
        self.history = []
        self.moves = 0
        self.pushes = 0

    def restart(self) -> None:
        """Reset the current level to its start and clear the undo history."""
        self.load_level(self.index)
        self.message = MSG_RESTARTED

    def next_level(self) -> None:
        """Load the next level, or set a message if this is the last one."""
        if self.index == len(self.levels) - 1:
            self.message = MSG_LAST_LEVEL
            return
        self.load_level(self.index + 1)
        self.message = f"Level {self.level.number}: {self.level.name}"

    def prev_level(self) -> None:
        """Load the previous level, or set a message if this is the first one."""
        if self.index == 0:
            self.message = MSG_FIRST_LEVEL
            return
        self.load_level(self.index - 1)
        self.message = f"Level {self.level.number}: {self.level.name}"

    # ----- movement -----------------------------------------------------------

    def move(self, d: str) -> str:
        """Try one step in direction d. Mutates the game and returns MOVED, PUSHED, or BLOCKED.

        This is only the movement rule. It does not set the
        message or check for a win; move_sequence does that.
        """
        dr, dc = DIRECTIONS[d]
        row, col = self.player
        ahead = (row + dr, col + dc)

        if self.level.is_wall(ahead):
            return BLOCKED

        if ahead in self.boxes:
            beyond = (row + 2 * dr, col + 2 * dc)
            if self.level.is_wall(beyond) or beyond in self.boxes:
                return BLOCKED
            # Push: the box moves into 'beyond', the player into 'ahead'.
            self.boxes.remove(ahead)
            self.boxes.add(beyond)
            self.player = ahead
            self.moves += 1
            self.pushes += 1
            self.history.append((d, True))
            return PUSHED

        self.player = ahead
        self.moves += 1
        self.history.append((d, False))
        return MOVED

    def move_sequence(self, ds: list[str]) -> None:
        """Perform several moves and set the message by priority.

        Stops at the first blocked move, or as soon as the level is solved.
        Priority: win message, then stuck warning, then blocked message.
        """
        done = 0
        blocked = False
        for d in ds:
            if self.move(d) == BLOCKED:
                blocked = True
                break
            done += 1
            if self.is_solved():
                break

        # The win check only counts after a successful move.
        if done > 0 and self.is_solved():
            self.record_win()
        elif self.has_stuck_box():
            self.message = MSG_STUCK
        elif blocked and done == 0:
            self.message = MSG_BLOCKED
        elif blocked:
            self.message = f"Blocked after {done} of {len(ds)} moves."
        else:
            self.message = ""

    def record_win(self) -> None:
        """Mark the current level completed and set the matching win message."""
        self.completed.add(self.level.number)      # a set, so no duplicates
        text = f"Level complete! {self.moves} moves, {self.pushes} pushes."
        if len(self.completed) == len(self.levels):
            self.message = text + " You have completed every level!"
        else:
            self.message = text + " Type n for the next level."

    def undo(self) -> bool:
        """Undo the last successful step by reversing it. Returns False if none."""
        if len(self.history) == 0:
            self.message = MSG_NOTHING_TO_UNDO
            return False

        d, pushed = self.history.pop()
        dr, dc = DIRECTIONS[d]
        row, col = self.player
        if pushed:
            # The box we pushed is one square ahead of us; pull it back to our square.
            self.boxes.remove((row + dr, col + dc))
            self.boxes.add((row, col))
            self.pushes -= 1
        # Step backwards.
        self.player = (row - dr, col - dc)
        self.moves -= 1

        if self.has_stuck_box():
            self.message = MSG_STUCK
        else:
            self.message = ""
        return True

    # ----- queries ------------------------------------------------------------

    def is_solved(self) -> bool:
        """True when every box is on a target."""
        for box in self.boxes:
            if not self.level.is_target(box):
                return False
        return True

    def has_stuck_box(self) -> bool:
        """True if any box is in a dead corner."""
        for box in self.boxes:
            if self.level.is_dead_corner(box):
                return True
        return False
