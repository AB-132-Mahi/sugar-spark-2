extends SceneTree

const BOARD_SIZE := 9
const SEEDS_PER_LEVEL := 6

func _layout_signature(positions: Array) -> String:
    var parts: Array[String] = []
    for position in positions:
        parts.append("%d,%d" % [position.x, position.y])
    parts.sort()
    return ";".join(parts)

func _initialize() -> void:
    var game_script = load("res://game/scripts/main.gd")
    if game_script == null:
        push_error("Early-level audit could not load the Sugar Spark game script.")
        quit(1)
        return

    var game: Variant = game_script.new()
    game.grid = GridContainer.new()
    game.add_child(game.grid)
    game.unlocked_level = 200

    # Audit every first 200 levels, not only a handful of milestones.
    # Multiple fixed seeds expose random layouts that happen to be unfair.
    var boards_checked := 0
    var standard_layouts: Dictionary = {}
    var boss_layouts: Dictionary = {}
    for level_number in range(1, 201):
        game.level = level_number
        var base_moves: int = int(game._level_move_budget(level_number))
        if base_moves < 20 or base_moves > 30:
            push_error("Level %d has an out-of-range base move budget: %d." % [level_number, base_moves])
            quit(1)
            return

        var is_colour_goal := level_number % 4 == 0
        var expected_target: int = int(game._level_target_for_level(level_number, is_colour_goal))
        if expected_target < 1 or expected_target > 81:
            push_error("Level %d has an invalid objective target: %d." % [level_number, expected_target])
            quit(1)
            return

        game._reset_level_state(level_number)
        if level_number >= 10 and level_number % 5 != 0:
            var regular_layout: Array = game._standard_obstacle_formation(level_number)
            standard_layouts[_layout_signature(regular_layout)] = true
        var expected_moves: int = maxi(15, base_moves - int(game._boss_move_penalty(level_number)))
        var boss_target_bonus: int = int(game._boss_target_bonus(level_number))
        if game.moves != expected_moves:
            push_error("Level %d starts with %d moves; expected %d after boss tuning." % [level_number, game.moves, expected_moves])
            quit(1)
            return
        if game.target != expected_target + boss_target_bonus:
            push_error("Level %d starts with objective %d; expected %d including boss tuning." % [level_number, game.target, expected_target + boss_target_bonus])
            quit(1)
            return

        var expected_type: int = (int(level_number / 4 - 1) % game.TYPES.size()) if is_colour_goal else -1
        if game.target_type != expected_type:
            push_error("Level %d selected the wrong objective type." % level_number)
            quit(1)
            return
        if is_colour_goal and game._objective_type_name(game.target_type) == "ANY SUGAR":
            push_error("Colour-goal level %d did not resolve to a named Sugar colour." % level_number)
            quit(1)
            return

        for seed_index in range(SEEDS_PER_LEVEL):
            seed(910000 + level_number * 100 + seed_index)
            game._create_board()
            boards_checked += 1

            if game.board.size() != BOARD_SIZE:
                push_error("Level %d seed %d generated the wrong board height." % [level_number, seed_index])
                quit(1)
                return
            for row_index in range(BOARD_SIZE):
                if game.board[row_index].size() != BOARD_SIZE:
                    push_error("Level %d seed %d generated a malformed row %d." % [level_number, seed_index, row_index])
                    quit(1)
                    return

            if not game._board_has_no_start_matches():
                push_error("Level %d seed %d begins with a free match." % [level_number, seed_index])
                quit(1)
                return
            if not game._board_has_valid_move():
                push_error("Level %d seed %d has no legal opening swap." % [level_number, seed_index])
                quit(1)
                return

            var blocker_count := 0
            var blocker_positions: Array[Vector2i] = []
            for y in range(BOARD_SIZE):
                for x in range(BOARD_SIZE):
                    if game.board[y][x] == -2:
                        blocker_positions.append(Vector2i(x, y))
            if level_number >= 10 and level_number % 5 == 0 and seed_index == 0:
                boss_layouts[_layout_signature(blocker_positions)] = true

            for row in game.board:
                for piece in row:
                    if piece == -2:
                        blocker_count += 1
                    elif piece < 0 or piece >= game.TYPES.size():
                        push_error("Level %d seed %d contains an unsupported board cell." % [level_number, seed_index])
                        quit(1)
                        return

            if level_number < 10 and blocker_count != 0:
                push_error("Tutorial level %d unexpectedly contains blockers." % level_number)
                quit(1)
                return
            if level_number >= 10 and blocker_count < 2:
                push_error("Obstacle level %d did not introduce its blocker mechanic." % level_number)
                quit(1)
                return
            if blocker_count > 12:
                push_error("Level %d exceeds the readable blocker limit." % level_number)
                quit(1)
                return

    if standard_layouts.size() < 8:
        push_error("Expected 8 distinct regular obstacle layouts; found %d." % standard_layouts.size())
        quit(1)
        return
    if boss_layouts.size() < 8:
        push_error("Expected 8 distinct boss obstacle layouts; found %d." % boss_layouts.size())
        quit(1)
        return

    var launch_window_boards_checked := boards_checked

    # Extend coverage beyond the launch window without pretending that a
    # handful of seeds replaces human balance testing. These checkpoints cover
    # chapter transitions, boss milestones, and both progression-cap expansions.
    game.unlocked_level = 5000
    var milestone_levels: Array[int] = [201, 250, 500, 750, 799, 800, 801, 999, 1000, 1499, 1500, 1501, 1999, 2000, 4999, 5000]
    for level_number in milestone_levels:
        game.level = level_number
        game._reset_level_state(level_number)
        var milestone_moves: int = int(game.moves)
        var milestone_target: int = int(game.target)
        if milestone_moves < 15 or milestone_moves > 30:
            push_error("Milestone level %d has an unsafe move budget: %d." % [level_number, milestone_moves])
            quit(1)
            return
        if milestone_target < 1 or milestone_target > 81:
            push_error("Milestone level %d has an out-of-range collection target: %d." % [level_number, milestone_target])
            quit(1)
            return
        for seed_index in range(3):
            seed(920000 + level_number * 10 + seed_index)
            game._create_board()
            boards_checked += 1
            if not game._board_has_no_start_matches() or not game._board_has_valid_move():
                push_error("Milestone level %d seed %d generated an unfair opening board." % [level_number, seed_index])
                quit(1)
                return
            var milestone_blockers := 0
            for row in game.board:
                for piece in row:
                    if piece == -2:
                        milestone_blockers += 1
                    elif piece < 0 or piece >= game.TYPES.size():
                        push_error("Milestone level %d seed %d generated an unsupported cell." % [level_number, seed_index])
                        quit(1)
                        return
            if milestone_blockers > 15:
                push_error("Milestone level %d seed %d exceeds the blocker readability limit." % [level_number, seed_index])
                quit(1)
                return

    print("Sugar Spark milestone audit passed: %d deterministic boards across levels 201–5000 checkpoints." % (milestone_levels.size() * 3))

    game.free()
    print("Sugar Spark early-level audit passed: %d boards across levels 1–200, with distinct regular and boss layouts." % launch_window_boards_checked)
    quit(0)
