extends SceneTree

func _initialize() -> void:
    call_deferred("_run_tests")

func _run_tests() -> void:
    var packed_scene := load("res://game/scenes/main.tscn") as PackedScene
    var game: Variant = packed_scene.instantiate()
    root.add_child(game)
    await process_frame

    game.unlocked_level = 100
    game._start_selected_level(4)
    await process_frame
    await process_frame
    if game.level != 4 or game.target_type != 0:
        push_error("Level 4 should start with the Azure Sugar objective.")
        quit(1)
        return
    if game.board.size() != 10 or not game._find_matches().is_empty() or not game._board_has_valid_move():
        push_error("Level 4 board must be 10x10, match-free at start, and have a legal move.")
        quit(1)
        return

    game._start_selected_level(10)
    await process_frame
    await process_frame
    var blocker_count := 0
    for row in game.board:
        for piece in row:
            if piece == -2:
                blocker_count += 1
    if blocker_count < 2 or not game._board_has_valid_move():
        push_error("Level 10 milestone board must contain blockers and at least one legal move.")
        quit(1)
        return

    game.unlocked_level = 800
    if game._level_cap() != 2000:
        push_error("Level cap should expand to 2,000 at level 800.")
        quit(1)
        return
    game.unlocked_level = 1500
    if game._level_cap() != 5000:
        push_error("Level cap should expand to 5,000 at level 1,500.")
        quit(1)
        return

    game.queue_free()
    print("Sugar Spark gameplay logic smoke tests passed.")
    quit(0)
