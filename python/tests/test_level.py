"""Tests for level.py: parsing, validation, padding, and loading."""

import unittest
from pathlib import Path

from level import FLOOR, TARGET, WALL, LevelError, load_levels, parse_level, parse_levels

EXPECTED_NAMES = [
    "First Push", "Around the Corner", "Side by Side", "Switchback", "The Hallway",
    "Storage Room", "Tight Quarters", "Loading Dock", "Crossroads", "Final Exam",
]


class TestParseLevel(unittest.TestCase):

    def test_valid_level(self) -> None:
        level = parse_level(1, "Test", ["#######",
                                        "# @$ .#",
                                        "#######"])
        self.assertEqual(level.number, 1)
        self.assertEqual(level.name, "Test")
        self.assertEqual(level.width, 7)
        self.assertEqual(level.height, 3)
        self.assertEqual(level.start_player, (1, 2))
        self.assertEqual(level.start_boxes, {(1, 3)})
        self.assertEqual(level.targets, {(1, 5)})
        # The grid holds tiles only: the player and box squares are floor.
        self.assertEqual(level.grid[1], [WALL, FLOOR, FLOOR, FLOOR, FLOOR, TARGET, WALL])

    def test_ragged_rows_are_padded(self) -> None:
        level = parse_level(1, "Ragged", ["  ###",
                                          "###@#####",
                                          "#$.#"])
        self.assertEqual(level.width, 9)
        for row in level.grid:
            self.assertEqual(len(row), 9)
        self.assertEqual(level.grid[2][4:], [FLOOR] * 5)

    def test_box_and_player_on_target(self) -> None:
        level = parse_level(1, "Stars", ["#####",
                                         "#*+ #",
                                         "#$  #",
                                         "#####"])
        self.assertEqual(level.start_player, (1, 2))
        self.assertEqual(level.start_boxes, {(1, 1), (2, 1)})
        self.assertEqual(level.targets, {(1, 1), (1, 2)})
        self.assertTrue(level.is_target((1, 2)))   # the player stands on a target

    def test_outside_grid_is_wall(self) -> None:
        level = parse_level(1, "Small", ["@$."])
        self.assertTrue(level.is_wall((-1, 0)))
        self.assertTrue(level.is_wall((0, 3)))
        self.assertFalse(level.is_wall((0, 0)))

    def test_zero_players(self) -> None:
        with self.assertRaises(LevelError) as cm:
            parse_level(2, "Nobody", ["#$.#"])
        self.assertEqual(str(cm.exception), "Level 2 (Nobody): expected exactly one player, found 0")

    def test_two_players(self) -> None:
        with self.assertRaises(LevelError) as cm:
            parse_level(1, "Twins", ["#@@$.#"])
        self.assertEqual(str(cm.exception), "Level 1 (Twins): expected exactly one player, found 2")

    def test_no_boxes(self) -> None:
        with self.assertRaises(LevelError) as cm:
            parse_level(1, "Empty", ["#@ #"])
        self.assertEqual(str(cm.exception), "Level 1 (Empty): level has no boxes")

    def test_box_target_mismatch(self) -> None:
        with self.assertRaises(LevelError) as cm:
            parse_level(1, "Uneven", ["#@$$.#"])
        self.assertEqual(str(cm.exception), "Level 1 (Uneven): found 2 boxes but 1 targets")

    def test_bad_character(self) -> None:
        with self.assertRaises(LevelError) as cm:
            parse_level(3, "Typo", ["#####",
                                    "#@$x#"])
        self.assertEqual(str(cm.exception), "Level 3 (Typo): unexpected character 'x' at row 1, column 3")

    def test_no_grid_rows(self) -> None:
        with self.assertRaises(LevelError) as cm:
            parse_level(1, "Blank", [])
        self.assertEqual(str(cm.exception), "Level 1 (Blank): level has no grid rows")


class TestDeadCorner(unittest.TestCase):

    def setUp(self) -> None:
        self.level = parse_level(1, "Corners", ["######",
                                                "#    #",
                                                "# @$ #",
                                                "#   .#",
                                                "######"])

    def test_corner_is_dead(self) -> None:
        self.assertTrue(self.level.is_dead_corner((1, 1)))
        self.assertTrue(self.level.is_dead_corner((1, 4)))

    def test_corner_target_is_not_dead(self) -> None:
        self.assertFalse(self.level.is_dead_corner((3, 4)))

    def test_wall_on_one_side_is_not_dead(self) -> None:
        self.assertFalse(self.level.is_dead_corner((1, 2)))   # wall above only
        self.assertFalse(self.level.is_dead_corner((2, 1)))   # wall left only

    def test_open_square_is_not_dead(self) -> None:
        self.assertFalse(self.level.is_dead_corner((2, 2)))


class TestParseLevels(unittest.TestCase):

    def test_groups_by_header_and_skips_blank_lines(self) -> None:
        lines = ["; One\n", "#@$.#\n", "\n", "   \n", ";  Two  \n", "#.$@#\n"]
        levels = parse_levels(lines)
        self.assertEqual(len(levels), 2)
        self.assertEqual(levels[0].name, "One")
        self.assertEqual(levels[1].name, "Two")
        self.assertEqual(levels[1].number, 2)
        self.assertEqual(levels[0].height, 1)

    def test_crlf_endings_are_stripped(self) -> None:
        lines = ["; Windows\r\n", "#####\r\n", "#@$.#\r\n", "#####\r\n"]
        levels = parse_levels(lines)
        self.assertEqual(levels[0].name, "Windows")
        self.assertEqual(levels[0].width, 5)      # no stray '\r' column
        self.assertEqual(levels[0].start_player, (1, 1))

    def test_grid_line_before_any_name(self) -> None:
        with self.assertRaises(LevelError) as cm:
            parse_levels(["\n", "#@$.#\n", "; Late\n"])
        self.assertEqual(str(cm.exception), "Line 2: grid line found before any level name")

    def test_error_reports_level_number(self) -> None:
        with self.assertRaises(LevelError) as cm:
            parse_levels(["; Good\n", "#@$.#\n", "; Bad\n", "#@$#\n"])
        self.assertEqual(str(cm.exception), "Level 2 (Bad): found 1 boxes but 0 targets")

    def test_no_levels_returns_empty_list(self) -> None:
        self.assertEqual(parse_levels(["\n", "  \n"]), [])


class TestLoadLevels(unittest.TestCase):

    def test_loads_the_ten_shared_levels(self) -> None:
        levels = load_levels()
        self.assertEqual(len(levels), 10)
        names = [level.name for level in levels]
        self.assertEqual(names, EXPECTED_NAMES)

    def test_missing_file(self) -> None:
        missing = Path("no_such_dir") / "missing.txt"
        with self.assertRaises(LevelError) as cm:
            load_levels(missing)
        self.assertEqual(str(cm.exception), f"Could not open level file: {missing}")


if __name__ == "__main__":
    unittest.main()
