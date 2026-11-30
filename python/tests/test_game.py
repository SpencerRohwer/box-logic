"""Tests for game.py: movement, multi-move, undo, restart, levels, win, stuck."""

import unittest

from game import BLOCKED, MOVED, PUSHED, Game, MSG_STUCK
from level import load_levels, parse_level
from main import (CMD_HINT, CMD_MOVE, CMD_NEXT, CMD_NO_INPUT, CMD_PREV, CMD_QUIT,
                  CMD_RESTART, CMD_UNDO, CMD_UNKNOWN, parse_command)

# Reference solutions: the shortest solution the solver finds for each level.
REFERENCE_SOLUTIONS = [
    "dd",
    "sddwdss",
    "waasswwass",
    "wsswaassddwwdw",
    "ddsdddaaawwddddsswwaaasasddd",
    "wddddwwwaasaawasswdddwddssssaaaaaawddddsddwwwaaaawasswdddddsssaaaaaawd",
    "wawdwassddwssdww",
    "sawwaaawwddsdsasswdddwa",
    "wawdwawdssddsddwaaaddwwas",
    "asaawdwwdddwdssswwaassaddsdwwwawdsaaawasssdsa",
]


def make_game(*rows: str) -> Game:
    """A one-level game built from inline rows."""
    return Game([parse_level(1, "Test", list(rows))])


# A general-purpose test board:
#   player (2,2), boxes (2,3) and (2,5), targets (2,6) and (3,6).
BOARD = ["########",
         "#      #",
         "# @$ $.#",
         "#     .#",
         "########"]


class TestMovement(unittest.TestCase):

    def test_step_onto_floor(self) -> None:
        game = make_game(*BOARD)
        self.assertEqual(game.move("w"), MOVED)
        self.assertEqual(game.player, (1, 2))
        self.assertEqual((game.moves, game.pushes), (1, 0))

    def test_blocked_by_wall_changes_nothing(self) -> None:
        game = make_game(*BOARD)
        game.move("w")
        self.assertEqual(game.move("w"), BLOCKED)
        self.assertEqual(game.player, (1, 2))
        self.assertEqual((game.moves, game.pushes), (1, 0))
        self.assertEqual(len(game.history), 1)

    def test_push_box(self) -> None:
        game = make_game(*BOARD)
        self.assertEqual(game.move("d"), PUSHED)
        self.assertEqual(game.player, (2, 3))
        self.assertEqual(game.boxes, {(2, 4), (2, 5)})
        self.assertEqual((game.moves, game.pushes), (1, 1))

    def test_push_blocked_by_second_box(self) -> None:
        game = make_game(*BOARD)
        game.move("d")                       # now the two boxes touch
        self.assertEqual(game.move("d"), BLOCKED)
        self.assertEqual(game.player, (2, 3))
        self.assertEqual(game.boxes, {(2, 4), (2, 5)})
        self.assertEqual((game.moves, game.pushes), (1, 1))

    def test_push_blocked_by_wall(self) -> None:
        game = make_game("######",
                         "# .@$#",
                         "######")
        self.assertEqual(game.move("d"), BLOCKED)
        self.assertEqual(game.boxes, {(1, 4)})
        self.assertEqual(game.moves, 0)

    def test_push_onto_target(self) -> None:
        game = make_game("#####",
                         "#@$.#",
                         "#####")
        self.assertEqual(game.move("d"), PUSHED)
        self.assertEqual(game.boxes, {(1, 3)})
        self.assertTrue(game.is_solved())

    def test_push_off_target(self) -> None:
        game = make_game("######",
                         "#@*  #",
                         "######")
        self.assertTrue(game.is_solved())
        self.assertEqual(game.move("d"), PUSHED)
        self.assertEqual(game.boxes, {(1, 3)})
        self.assertFalse(game.is_solved())

    def test_counters(self) -> None:
        game = make_game(*BOARD)
        game.move_sequence(list("wdsd"))      # step, step, push (box down to (3,3)), step
        self.assertEqual((game.moves, game.pushes), (4, 1))


class TestMoveSequence(unittest.TestCase):

    def test_single_blocked_move(self) -> None:
        game = make_game(*BOARD)
        game.move("w")                        # now directly below the top wall
        game.move_sequence(["w"])
        self.assertEqual(game.message, "Blocked!")

    def test_blocked_after_some_moves(self) -> None:
        game = make_game(*BOARD)
        game.move_sequence(["a", "a"])        # first succeeds, second hits the wall
        self.assertEqual(game.message, "Blocked after 1 of 2 moves.")

    def test_blocked_on_first_step_says_blocked(self) -> None:
        # Zero successful moves gives "Blocked!", not "Blocked after 0 of 3".
        game = make_game(*BOARD)
        game.move("w")
        game.move_sequence(list("wdd"))
        self.assertEqual(game.message, "Blocked!")
        self.assertEqual(game.moves, 1)       # the d moves were ignored

    def test_stops_at_first_blocked_move(self) -> None:
        game = make_game(*BOARD)
        game.move_sequence(list("wwdd"))      # second w is blocked; dd is ignored
        self.assertEqual(game.message, "Blocked after 1 of 4 moves.")
        self.assertEqual(game.player, (1, 2))
        self.assertEqual(game.moves, 1)

    def test_success_clears_message(self) -> None:
        game = make_game(*BOARD)
        game.move_sequence(["w"])
        self.assertEqual(game.message, "")

    def test_stops_when_solved(self) -> None:
        game = Game(load_levels())
        game.move_sequence(list("ddd"))       # level 1 is solved after "dd"
        self.assertEqual(game.moves, 2)
        self.assertTrue(game.is_solved())
        self.assertEqual(game.message, "Level complete! 2 moves, 2 pushes. Type n for the next level.")

    def test_moving_on_solved_board_shows_win_again(self) -> None:
        # The win check runs after every successful move.
        game = Game(load_levels())
        game.move_sequence(list("dd"))
        game.move_sequence(list("aa"))        # stops after one step: still solved
        self.assertEqual(game.moves, 3)
        self.assertEqual(game.message, "Level complete! 3 moves, 2 pushes. Type n for the next level.")
        self.assertEqual(game.completed, {1})


class TestUndoRestart(unittest.TestCase):

    def test_undo_move(self) -> None:
        game = make_game(*BOARD)
        game.move("w")
        self.assertTrue(game.undo())
        self.assertEqual(game.player, (2, 2))
        self.assertEqual(game.moves, 0)
        self.assertEqual(game.message, "")

    def test_undo_push(self) -> None:
        game = make_game(*BOARD)
        game.move("w")                        # one ordinary step first, so counters are not all 0
        before = (game.player, set(game.boxes), game.moves, game.pushes)
        game.move_sequence(list("sd"))        # step back down, then push the box right
        game.undo()                           # undo the push
        game.undo()                           # undo the step
        self.assertEqual(game.pushes, 0)
        self.assertEqual((game.player, game.boxes, game.moves, game.pushes), before)

    def test_undo_all_the_way_back(self) -> None:
        game = make_game(*BOARD)
        game.move_sequence(list("dwds"))
        for _ in range(4):
            self.assertTrue(game.undo())
        self.assertEqual(game.player, (2, 2))
        self.assertEqual(game.boxes, {(2, 3), (2, 5)})
        self.assertEqual((game.moves, game.pushes), (0, 0))

    def test_undo_with_empty_history(self) -> None:
        game = make_game(*BOARD)
        self.assertFalse(game.undo())
        self.assertEqual(game.message, "Nothing to undo.")

    def test_restart(self) -> None:
        game = make_game(*BOARD)
        game.move_sequence(list("dwd"))
        game.restart()
        self.assertEqual(game.player, (2, 2))
        self.assertEqual(game.boxes, {(2, 3), (2, 5)})
        self.assertEqual((game.moves, game.pushes), (0, 0))
        self.assertEqual(game.history, [])
        self.assertEqual(game.message, "Level restarted.")
        self.assertFalse(game.undo())         # restart cannot be undone

    def test_restart_does_not_change_level_start(self) -> None:
        game = make_game(*BOARD)
        game.move("d")
        self.assertEqual(game.level.start_boxes, {(2, 3), (2, 5)})


class TestLevels(unittest.TestCase):

    def test_next_and_prev(self) -> None:
        game = Game(load_levels())
        game.prev_level()
        self.assertEqual(game.message, "This is the first level.")
        game.move("d")
        game.next_level()
        self.assertEqual(game.message, "Level 2: Around the Corner")
        self.assertEqual((game.index, game.moves, game.history), (1, 0, []))
        game.prev_level()
        self.assertEqual(game.player, game.level.start_player)   # level 1 loaded fresh

    def test_next_on_last_level(self) -> None:
        game = Game(load_levels())
        for _ in range(9):
            game.next_level()
        game.next_level()
        self.assertEqual(game.index, 9)
        self.assertEqual(game.message, "This is the last level.")


class TestWin(unittest.TestCase):

    def test_reference_solutions_solve_every_level(self) -> None:
        levels = load_levels()
        for i in range(len(levels)):
            game = Game(levels)
            game.load_level(i)
            game.move_sequence(list(REFERENCE_SOLUTIONS[i]))
            self.assertTrue(game.is_solved(), f"level {i + 1}")
            self.assertEqual(game.moves, len(REFERENCE_SOLUTIONS[i]))
            self.assertEqual(game.completed, {i + 1})

    def test_all_levels_message(self) -> None:
        game = Game(load_levels())
        for i in range(10):
            game.move_sequence(list(REFERENCE_SOLUTIONS[i]))
            if i < 9:
                self.assertTrue(game.message.endswith("Type n for the next level."))
                game.next_level()
        self.assertEqual(game.completed, set(range(1, 11)))
        self.assertTrue(game.message.endswith("You have completed every level!"))

    def test_completed_survives_level_change(self) -> None:
        game = Game(load_levels())
        game.move_sequence(list("dd"))
        game.next_level()
        game.prev_level()
        self.assertEqual(game.completed, {1})
        self.assertFalse(game.is_solved())


class TestStuck(unittest.TestCase):

    def test_stuck_warning_after_bad_push(self) -> None:
        game = Game(load_levels())
        game.next_level()                     # level 2: Around the Corner
        game.move_sequence(list("ssdw"))      # push the box up against the top wall
        self.assertEqual(game.message, "")
        game.move_sequence(list("dwa"))       # push it left into the top-left corner
        self.assertTrue(game.has_stuck_box())
        self.assertEqual(game.message, MSG_STUCK)

    def test_stuck_beats_blocked(self) -> None:
        game = Game(load_levels())
        game.next_level()
        game.move_sequence(list("ssdwdwa"))
        game.move_sequence(["a"])             # pushing the stuck box into the wall is blocked
        self.assertEqual(game.message, MSG_STUCK)

    def test_undo_clears_stuck_warning(self) -> None:
        game = Game(load_levels())
        game.next_level()
        game.move_sequence(list("ssdwdwa"))
        game.undo()
        self.assertEqual(game.message, "")


class TestParseCommand(unittest.TestCase):

    def test_mixed_case_move_string(self) -> None:
        self.assertEqual(parse_command("WWdd"), (CMD_MOVE, ["w", "w", "d", "d"]))

    def test_padded_word_command(self) -> None:
        self.assertEqual(parse_command("  hint "), (CMD_HINT, []))

    def test_empty_line(self) -> None:
        self.assertEqual(parse_command(""), (CMD_NO_INPUT, []))
        self.assertEqual(parse_command("  \r\n"), (CMD_NO_INPUT, []))

    def test_unknown(self) -> None:
        self.assertEqual(parse_command("x"), (CMD_UNKNOWN, []))

    def test_mixed_letters_are_not_moves(self) -> None:
        self.assertEqual(parse_command("wq"), (CMD_UNKNOWN, []))

    def test_single_letter_commands(self) -> None:
        self.assertEqual(parse_command("u")[0], CMD_UNDO)
        self.assertEqual(parse_command("R")[0], CMD_RESTART)
        self.assertEqual(parse_command("n")[0], CMD_NEXT)
        self.assertEqual(parse_command("p")[0], CMD_PREV)
        self.assertEqual(parse_command("q\n")[0], CMD_QUIT)


if __name__ == "__main__":
    unittest.main()
