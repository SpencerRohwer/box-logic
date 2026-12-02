"""Breadth-first search solver.

The search works on lightweight, immutable *states* instead of Game
objects: a state is (player position, sorted tuple of box positions).
Tuples are hashable, so states can go straight into Python's built-in
set and dict.
"""

from collections import deque
from dataclasses import dataclass

from game import BLOCKED, DIRECTION_ORDER, DIRECTIONS, MOVED, PUSHED
from level import Level, Pos

SEARCH_LIMIT = 200_000

# (player, boxes sorted by row then column). Sorting means two states with
# the same boxes are equal no matter which box moved last.
State = tuple[Pos, tuple[Pos, ...]]


@dataclass
class SolveResult:
    """What the solver returns: the solution path (or None) and the number of states explored."""

    path: list[str] | None      # directions from the start state, or None if not found
    explored: int               # size of the visited set when the search stopped


def make_state(player: Pos, boxes: set[Pos] | list[Pos]) -> State:
    """Build a solver state: the player position plus the box positions as a sorted tuple."""
    return (player, tuple(sorted(boxes)))


def state_is_solved(level: Level, state: State) -> bool:
    """True if every box in the state is on a target."""
    for box in state[1]:
        if not level.is_target(box):
            return False
    return True


def next_state(level: Level, state: State, d: str) -> tuple[str, State | None]:
    """The movement rules again, but without changing anything.

    Game.move cannot be reused here because it mutates the game in place,
    so this duplicates its logic and builds a brand-new state instead.
    Returns (MOVED or PUSHED, new state) or (BLOCKED, None).
    """
    player, boxes = state
    dr, dc = DIRECTIONS[d]
    row, col = player
    ahead = (row + dr, col + dc)

    if level.is_wall(ahead):
        return (BLOCKED, None)

    if ahead in boxes:
        beyond = (row + 2 * dr, col + 2 * dc)
        if level.is_wall(beyond) or beyond in boxes:
            return (BLOCKED, None)
        new_boxes = list(boxes)
        new_boxes.remove(ahead)
        new_boxes.append(beyond)
        return (PUSHED, make_state(ahead, new_boxes))

    return (MOVED, (ahead, boxes))       # boxes unchanged, so still sorted


def solve(level: Level, player: Pos, boxes: set[Pos], limit: int = SEARCH_LIMIT) -> SolveResult:
    """Find a shortest solution (in moves) from the given position, using the exact same algorithm as the SML version."""
    start = make_state(player, boxes)

    if state_is_solved(level, start):
        return SolveResult([], 1)
    for box in start[1]:
        if level.is_dead_corner(box):
            return SolveResult(None, 0)

    visited: set[State] = {start}
    # parent[s] = (the state we came from, the direction we moved to reach s)
    parent: dict[State, tuple[State, str]] = {}
    queue: deque[State] = deque([start])

    while len(queue) > 0:
        current = queue.popleft()
        for d in DIRECTION_ORDER:                    # Up, Down, Left, Right
            result, new = next_state(level, current, d)
            if result == BLOCKED or new is None:
                continue
            if result == PUSHED:
                # The pushed box is one square beyond the player's new position.
                dr, dc = DIRECTIONS[d]
                pushed_box = (new[0][0] + dr, new[0][1] + dc)
                if level.is_dead_corner(pushed_box):
                    continue
            if new in visited:
                continue
            if len(visited) >= limit:
                return SolveResult(None, len(visited))
            visited.add(new)
            parent[new] = (current, d)
            if state_is_solved(level, new):          # goal check on generation
                return SolveResult(build_path(parent, start, new), len(visited))
            queue.append(new)

    return SolveResult(None, len(visited))           # every reachable state was tried


def build_path(parent: dict[State, tuple[State, str]], start: State, goal: State) -> list[str]:
    """Walk back from the goal to the start through the parent links, then reverse."""
    path: list[str] = []
    current = goal
    while current != start:
        previous, d = parent[current]
        path.append(d)
        current = previous
    path.reverse()
    return path
