"""Tests for solver.py. The main test checks every level against the expected results."""

import unittest

from game import BLOCKED, MOVED, PUSHED, Game
from level import load_levels, parse_level
from solver import make_state, next_state, solve

# (shortest solution, states explored) for each level. The SML tests expect the same values.
EXPECTED = [
    ("dd", 13),
    ("sddwdss", 159),
    ("waasswwass", 376),
    ("wsswaassddwwdw", 461),
    ("ddsdddaaawwddddsswwaaasasddd", 1155),
    ("wddddwwwaasaawasswdddwddssssaaaaaawddddsddwwwaaaawasswdddddsssaaaaaawd", 4076),
    ("wawdwassddwssdww", 3992),
    ("sawwaaawwddsdsasswdddwa", 6700),
    ("wawdwawdssddsddwaaaddwwas", 8995),
    ("asaawdwwdddwdssswwaassaddsdwwwawdsaaawasssdsa", 86161),
]


class TestNextState(unittest.TestCase):

    def setUp(self) -> None:
        self.level = parse_level(1, "T", ["######",
                                          "#@$ .#",
                                          "######"])
        self.start = make_state(self.level.start_player, self.level.start_boxes)

    def test_moved_blocked_pushed(self) -> None:
        self.assertEqual(next_state(self.level, self.start, "w"), (BLOCKED, None))
        result, new = next_state(self.level, self.start, "d")
        self.assertEqual(result, PUSHED)
        self.assertEqual(new, ((1, 2), ((1, 3),)))
        result, back = next_state(self.level, new, "a")
        self.assertEqual((result, back), (MOVED, ((1, 1), ((1, 3),))))

    def test_does_not_mutate(self) -> None:
        next_state(self.level, self.start, "d")
        self.assertEqual(self.start, ((1, 1), ((1, 2),)))

    def test_boxes_stay_sorted(self) -> None:
        level = parse_level(1, "T", ["#######",
                                     "# .   #",
                                     "#$@$ .#",
                                     "#######"])
        state = make_state(level.start_player, level.start_boxes)
        _, new = next_state(level, state, "d")     # push the right box: still sorted
        self.assertEqual(new, ((2, 3), ((2, 1), (2, 4))))


class TestSolve(unittest.TestCase):

    def test_every_level_matches_reference_table(self) -> None:
        levels = load_levels()
        for i in range(len(levels)):
            level = levels[i]
            with self.subTest(level=i + 1):
                result = solve(level, level.start_player, level.start_boxes)
                expected_path, expected_explored = EXPECTED[i]
                self.assertIsNotNone(result.path)
                self.assertEqual("".join(result.path), expected_path)
                self.assertEqual(len(result.path), len(expected_path))
                self.assertEqual(result.explored, expected_explored)

    def test_already_solved(self) -> None:
        level = parse_level(1, "T", ["#####",
                                     "#@* #",
                                     "#####"])
        result = solve(level, level.start_player, level.start_boxes)
        self.assertEqual((result.path, result.explored), ([], 1))

    def test_stuck_box(self) -> None:
        level = parse_level(1, "T", ["######",
                                     "#$ @.#",
                                     "######"])
        result = solve(level, level.start_player, level.start_boxes)
        self.assertEqual((result.path, result.explored), (None, 0))

    def test_search_limit(self) -> None:
        level = load_levels()[4]           # level 5 needs 1155 states
        result = solve(level, level.start_player, level.start_boxes, limit=10)
        self.assertIsNone(result.path)
        self.assertEqual(result.explored, 10)

    def test_solves_from_current_position(self) -> None:
        game = Game(load_levels())
        game.move("s")                     # level 1: step down, away from the box
        result = solve(game.level, game.player, game.boxes)
        self.assertEqual(result.path, ["w", "d", "d"])
        game.move_sequence(result.path)
        self.assertTrue(game.is_solved())

    def test_solver_does_not_change_game(self) -> None:
        game = Game(load_levels())
        solve(game.level, game.player, game.boxes)
        self.assertEqual(game.boxes, game.level.start_boxes)
        self.assertEqual(game.moves, 0)


if __name__ == "__main__":
    unittest.main()
