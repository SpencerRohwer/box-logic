"""Time the solver on every level from its start position.

Run from the repository root with:  python python/benchmark.py
Each level is solved RUNS times and the fastest time is reported, which
filters out one-off slowdowns from the rest of the system.
"""

import sys
import time

from level import LevelError, load_levels
from solver import solve

RUNS = 3


def main() -> None:
    """Load the levels, time the solver on each one, and print the results table."""
    try:
        levels = load_levels()
    except LevelError as error:
        print(error)
        sys.exit(1)

    print(f"{'Level':<7}{'Name':<21}{'Moves':>5}{'Explored':>10}{'Time (ms)':>12}")

    total_ms = 0.0
    for level in levels:
        best_ms = float("inf")
        for _ in range(RUNS):
            start = time.perf_counter()
            result = solve(level, level.start_player, level.start_boxes)
            elapsed_ms = (time.perf_counter() - start) * 1000.0
            if elapsed_ms < best_ms:
                best_ms = elapsed_ms
        total_ms += best_ms

        if result.path is None:
            moves_text = "-"
        else:
            moves_text = str(len(result.path))
        print(f"{level.number:<7}{level.name:<21}{moves_text:>5}{result.explored:>10}{best_ms:>12.1f}")

    print(f"{'Total':<7}{'':<21}{'':>5}{'':>10}{total_ms:>12.1f}")


if __name__ == "__main__":
    main()
