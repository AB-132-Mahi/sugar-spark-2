extends SceneTree

const BOARD_SIZE := 9

func _initialize() -> void:
    # Android release configuration must remain portrait-first and use the stable package ID.
    var viewport_width := int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
    var viewport_height := int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
    var project_orientation := int(ProjectSettings.get_setting("display/window/handheld/orientation", -1))
    var android_export_config := ConfigFile.new()
    if viewport_width != 720 or viewport_height != 1280 or project_orientation != 1:
        push_error("Project display settings must retain the 720x1280 portrait Android layout.")
        quit(1)
        return
    if android_export_config.load("res://export_presets.cfg") != OK:
        push_error("Android export preset must be present and readable by the release checks.")
        quit(1)
        return
    var android_package_id: String = str(android_export_config.get_value("preset.0.options", "package/unique_name", ""))
    var android_orientation := int(android_export_config.get_value("preset.0.options", "screen/orientation", -1))
    if android_package_id != "com.sugarspark.game" or android_orientation != 1:
        push_error("Android export must retain the production package ID and portrait orientation.")
        quit(1)
        return

    var game_script = load("res://game/scripts/main.gd")
    var game: Variant = game_script.new()
    game.grid = GridContainer.new()
    game.add_child(game.grid)

    # Shared menu buttons must have a clear keyboard/controller focus state
    # and tactile pressed styling, in addition to their normal/hover appearance.
    var menu_button: Button = game._make_button("TEST MENU", Callable(game, "_toggle_sfx"), 48)
    if menu_button.custom_minimum_size.y != 48 or menu_button.size_flags_horizontal != Control.SIZE_EXPAND_FILL:
        push_error("Menu buttons must retain their requested touch height and expand to the available width.")
        quit(1)
        return
    if menu_button.focus_mode != Control.FOCUS_ALL or menu_button.tooltip_text != "TEST MENU":
        push_error("Interactive menu buttons must expose keyboard focus and a readable action label.")
        quit(1)
        return
    for style_name in ["normal", "hover", "pressed", "focus"]:
        if menu_button.get_theme_stylebox(style_name) == null:
            push_error("Menu buttons must define a visible %s interaction style." % style_name)
            quit(1)
            return
    if menu_button.get_theme_color("font_color") != Color("#FFF8FF") or menu_button.get_theme_color("font_hover_color") != Color("#FFE16A"):
        push_error("Menu button text must remain high contrast and visibly respond to hover.")
        quit(1)
        return
    menu_button.free()

    # Sparky has distinct, bounded visual reactions for success, guidance and mistakes.
    var cheer_style: Dictionary = game._sparky_reaction_values("cheer")
    var think_style: Dictionary = game._sparky_reaction_values("think")
    var oops_style: Dictionary = game._sparky_reaction_values("oops")
    var mega_style: Dictionary = game._sparky_reaction_values("mega")
    var victory_style: Dictionary = game._sparky_reaction_values("victory")
    var encourage_style: Dictionary = game._sparky_reaction_values("encourage")
    if cheer_style["scale"].x <= 1.0 or cheer_style["tint"] != Color("#FFE16A"):
        push_error("Sparky's combo reaction must visibly celebrate with a warm highlight.")
        quit(1)
        return
    if think_style["scale"].y <= 1.0 or think_style["tint"] != Color("#A5E8FF"):
        push_error("Sparky's hint reaction must use a distinct thoughtful pose and cool highlight.")
        quit(1)
        return
    if oops_style["scale"].x >= 1.0 or oops_style["tint"] != Color("#FFB4A2"):
        push_error("Sparky's invalid-move reaction must be distinct from success and hint feedback.")
        quit(1)
        return
    if mega_style["scale"].x <= cheer_style["scale"].x or mega_style["duration"] >= cheer_style["duration"]:
        push_error("Sparky's mega-combo reaction must be more energetic and quicker than a regular combo.")
        quit(1)
        return
    if victory_style["tint"] != Color("#72E6A0") or encourage_style["tint"] != Color("#A5E8FF"):
        push_error("Sparky's win and retry reactions must use distinct positive feedback states.")
        quit(1)
        return

    # Sparky's avatar must contain the character art and its equipped accessory badge.
    var sparky_avatar: Control = game._make_sparky_avatar(Vector2(86, 129), 26)
    if sparky_avatar.custom_minimum_size != Vector2(86, 129) or sparky_avatar.get_child_count() != 2:
        push_error("Sparky's portrait avatar must preserve its compact layout and two visual layers.")
        quit(1)
        return
    var sparky_art: TextureRect = sparky_avatar.get_child(0) as TextureRect
    var sparky_badge: Label = sparky_avatar.get_child(1) as Label
    if sparky_art == null or sparky_art.texture != game.SPARKY_TEXTURE or sparky_badge == null or sparky_badge.text.is_empty():
        push_error("Sparky's character art and equipped accessory badge must both render.")
        quit(1)
        return
    sparky_avatar.free()

    # Long help and result screens use a vertical scroll region on short phones.
    var scroll_test_layout := VBoxContainer.new()
    var scroll_test_content: VBoxContainer = game._make_scroll_region(scroll_test_layout)
    if scroll_test_layout.get_child_count() != 1 or not (scroll_test_layout.get_child(0) is ScrollContainer):
        push_error("Long-form screens must place their content inside a scroll container.")
        quit(1)
        return
    var scroll_test := scroll_test_layout.get_child(0) as ScrollContainer
    if scroll_test.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED or scroll_test.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_AUTO or scroll_test_content.size_flags_horizontal != Control.SIZE_EXPAND_FILL:
        push_error("Long-form screens must scroll vertically without introducing horizontal overflow.")
        quit(1)
        return
    scroll_test_layout.free()

    # Boss UI labels must use real line breaks, not display literal \\n text.
    var boss_button_text: String = game._boss_level_button_text(25)
    if boss_button_text != "👑\n25" or boss_button_text.count("\n") != 1:
        push_error("Boss level map buttons must render the crown and level number on separate lines.")
        quit(1)
        return
    var boss_banner_text: String = game._boss_banner_text("JELLY JINX", "Jelly Jinx cuts your move limit. Stay sharp!")
    if boss_banner_text.count("\n") != 1 or not boss_banner_text.contains("JELLY JINX"):
        push_error("Boss encounter banners must render the boss name and hint on separate lines.")
        quit(1)
        return

    # The level map must paginate so late-game accounts never instantiate
    # thousands of buttons in one screen.
    game.unlocked_level = 1
    if game._map_page_bounds(0) != Vector2i(1, 21) or game._map_max_page() != 0:
        push_error("The first map page must show the first 21 levels and no unreachable page.")
        quit(1)
        return
    game.unlocked_level = 100
    if game._map_page_bounds(0) != Vector2i(1, 100) or game._map_page_bounds(1) != Vector2i(101, 120) or game._map_max_page() != 1:
        push_error("Map pagination must expose the next 20 locked levels without creating a huge grid.")
        quit(1)
        return
    game.unlocked_level = 800
    if game._level_cap() != 2000 or game._map_page_bounds(8) != Vector2i(801, 820):
        push_error("Map pagination must follow the expanded 2,000-level frontier.")
        quit(1)
        return
    game.unlocked_level = 1500
    if game._level_cap() != 5000 or game._map_page_bounds(15) != Vector2i(1501, 1520) or game._map_max_page() != 15:
        push_error("Map pagination must expose the 5,000-level frontier in bounded 100-level pages.")
        quit(1)
        return
    game.unlocked_level = 100
    if game._map_page_bounds(-5) != Vector2i(1, 100) or game._map_page_bounds(999) != Vector2i(101, 120):
        push_error("Map page bounds must clamp invalid page requests to the accessible range.")
        quit(1)
        return

    game.unlocked_level = 10
    if not game._level_map_tooltip(9).contains("Completed") or not game._level_map_tooltip(10).to_lower().contains("frontier") or not game._level_map_tooltip(11).contains("Locked") or not game._level_map_tooltip(10).contains("Boss encounter"):
        push_error("Level map nodes must explain completed, current, locked and boss states.")
        quit(1)
        return
    var cleared_map_button := Button.new()
    var frontier_map_button := Button.new()
    var locked_map_button := Button.new()
    game._style_level_map_button(cleared_map_button, 5)
    game._style_level_map_button(frontier_map_button, 10)
    game._style_level_map_button(locked_map_button, 11)
    if cleared_map_button.get_theme_stylebox("normal").bg_color != Color("#245B73") or frontier_map_button.get_theme_stylebox("normal").bg_color != Color("#6B4A19") or locked_map_button.get_theme_stylebox("normal").bg_color != Color("#302448"):
        push_error("Level map must visually distinguish completed, current frontier, and locked nodes.")
        quit(1)
        return
    if frontier_map_button.get_theme_stylebox("normal").border_width_left != 4 or cleared_map_button.get_theme_stylebox("normal").border_width_left != 2:
        push_error("The current level must have a stronger outline than completed map nodes.")
        quit(1)
        return
    cleared_map_button.free()
    frontier_map_button.free()
    locked_map_button.free()

    # Swipe gestures must resolve to one adjacent cell, ignore tiny movement,
    # prefer the dominant axis, and never wrap around board edges.
    var swipe_origin := Vector2i(4, 5)
    if game._swipe_target_cell(swipe_origin, Vector2(60, 8)) != Vector2i(5, 5):
        push_error("A right swipe must target the adjacent cell.")
        quit(1)
        return
    if game._swipe_target_cell(swipe_origin, Vector2(-60, 4)) != Vector2i(3, 5):
        push_error("A left swipe must target the adjacent cell.")
        quit(1)
        return
    if game._swipe_target_cell(swipe_origin, Vector2(5, -60)) != Vector2i(4, 4):
        push_error("An upward swipe must target the adjacent cell.")
        quit(1)
        return
    if game._swipe_target_cell(swipe_origin, Vector2(-5, 60)) != Vector2i(4, 6):
        push_error("A downward swipe must target the adjacent cell.")
        quit(1)
        return
    if game._swipe_target_cell(swipe_origin, Vector2(18, 4)) != Vector2i(-1, -1):
        push_error("A gesture below the swipe threshold must be ignored.")
        quit(1)
        return
    if game._swipe_target_cell(Vector2i(8, 5), Vector2(60, 0)) != Vector2i(-1, -1):
        push_error("A swipe beyond the right board edge must be rejected.")
        quit(1)
        return
    if game._swipe_target_cell(Vector2i(0, 0), Vector2(-60, 0)) != Vector2i(-1, -1):
        push_error("A swipe beyond the left board edge must be rejected.")
        quit(1)
        return
    if game._swipe_target_cell(Vector2i(-1, 0), Vector2(60, 0)) != Vector2i(-1, -1):
        push_error("A swipe beginning outside the board must be rejected.")
        quit(1)
        return

    if game._swipe_target_cell(swipe_origin, Vector2(30, 30)) != Vector2i(5, 5):
        push_error("A diagonal gesture with equal axes must resolve consistently to horizontal.")
        quit(1)
        return
    if game._swipe_target_cell(Vector2i(4, 0), Vector2(0, -60)) != Vector2i(-1, -1):
        push_error("An upward swipe from the top edge must be rejected.")
        quit(1)
        return
    if game._swipe_target_cell(Vector2i(4, 8), Vector2(0, 60)) != Vector2i(-1, -1):
        push_error("A downward swipe from the bottom edge must be rejected.")
        quit(1)
        return
    if game._touch_swipe_target(Vector2i(9, 9), Vector2(60, 0), true) != Vector2i(-1, -1):
        push_error("A cancelled gesture with an invalid origin must remain safely rejected.")
        quit(1)
        return

    # Cancelled Android touch sequences must never become accidental swaps.
    if game._touch_swipe_target(swipe_origin, Vector2(60, 0), true) != Vector2i(-1, -1):
        push_error("A cancelled touch gesture must be discarded.")
        quit(1)
        return
    if game._touch_swipe_target(swipe_origin, Vector2(60, 0), false) != Vector2i(5, 5):
        push_error("A normal touch release must still resolve to its adjacent cell.")
        quit(1)
        return

    # Portrait orientation is a release-critical Android requirement.
    if int(ProjectSettings.get_setting("display/window/handheld/orientation", -1)) != 1:
        push_error("Godot project orientation must be locked to portrait.")
        quit(1)
        return
    if int(ProjectSettings.get_setting("display/window/size/viewport_width", 0)) >= int(ProjectSettings.get_setting("display/window/size/viewport_height", 0)):
        push_error("The game viewport must remain portrait (height greater than width).")
        quit(1)
        return
    var export_config := ConfigFile.new()
    if export_config.load("res://export_presets.cfg") != OK or int(export_config.get_value("preset.0.options", "screen/orientation", -1)) != 1:
        push_error("Android export preset must explicitly force portrait orientation.")
        quit(1)
        return

    game.unlocked_level = 100
    game.level = 4
    game.target_type = 0
    game.target = 19
    game._create_board()
    game._create_board_cells()
    if game.board.size() != BOARD_SIZE or game.grid.columns != BOARD_SIZE or not game._find_matches().is_empty() or not game._board_has_valid_move():
        push_error("Level 4 board must be 9x9, match-free at start, and have a legal move.")
        quit(1)
        return

    # Off-tree test construction uses the compact portrait fallback from the game UI.
    var test_viewport_width: float = game.get_viewport_rect().size.x if game.is_inside_tree() else 360.0
    var expected_cell_size := clampf((test_viewport_width - 60.0) / float(BOARD_SIZE), 30.0, 72.0)
    if game.cells.size() != BOARD_SIZE or game.cells[0].size() != BOARD_SIZE or game.grid.get_child_count() != BOARD_SIZE * BOARD_SIZE:
        push_error("The responsive 9x9 board must create exactly 81 interactive cells (rows=%d, first_row=%d, grid_children=%d)." % [game.cells.size(), game.cells[0].size() if not game.cells.is_empty() else 0, game.grid.get_child_count()])
        quit(1)
        return
    if game.cells[0][0].focus_mode != Control.FOCUS_ALL or not game.cells[0][0].tooltip_text.contains("Sugar crystal"):
        push_error("Playable Sugar cells must expose keyboard focus and a clear piece description.")
        quit(1)
        return
    for cell_row in game.cells:
        for cell in cell_row:
            if absf(cell.custom_minimum_size.x - expected_cell_size) > 0.01 or absf(cell.custom_minimum_size.y - expected_cell_size) > 0.01:
                push_error("Board cells must scale evenly with the available portrait width.")
                quit(1)
                return
    if expected_cell_size < 30.0 or expected_cell_size > 72.0:
        push_error("Responsive board cells must remain within portrait layout bounds.")
        quit(1)
        return

    game.level = 10
    game._create_board()
    var blocker_count := 0
    for row in game.board:
        for piece in row:
            if piece == -2:
                blocker_count += 1
    if blocker_count < 2 or not game._board_has_valid_move():
        push_error("Level 10 milestone board must contain blockers and at least one legal move.")
        quit(1)
        return

    # Regular chapter levels rotate through eight authored blocker layouts.
    var regular_formation_signatures: Array[String] = []
    for regular_level in [11, 16, 21, 26, 31, 36, 41, 46]:
        game.level = regular_level
        game._create_board()
        var regular_positions: Array[String] = []
        for y in range(BOARD_SIZE):
            for x in range(BOARD_SIZE):
                if game.board[y][x] == -2:
                    regular_positions.append("%d,%d" % [x, y])
        regular_formation_signatures.append(",".join(regular_positions))
        if regular_positions.size() < 2 or not game._find_matches().is_empty() or not game._board_has_valid_move():
            push_error("Regular level %d must use a clean authored layout with a legal move." % regular_level)
            quit(1)
            return
    for i in range(1, regular_formation_signatures.size()):
        if regular_formation_signatures[i - 1] == regular_formation_signatures[i]:
            push_error("Regular chapter levels must rotate through distinct blocker formations.")
            quit(1)
            return

    # Validate every boss milestone through level 100, not just the first few.
    # Boss identity stays consistent within each 100-level world while authored board lanes
    # continue to vary across the expanded eight-layout boss pattern cycle.
    var formation_signatures: Array[String] = []
    var previous_boss_index := -1
    for milestone in range(10, 101, 5):
        game.level = milestone
        game._create_board()
        var boss_index := int((milestone - 1) / 100) % 3
        if game._boss_index_for_level(milestone) != boss_index:
            push_error("Boss rotation is incorrect at level %d." % milestone)
            quit(1)
            return
        if game._boss_move_penalty(milestone) != (3 if boss_index == 1 else 0):
            push_error("Boss move modifier is incorrect at level %d." % milestone)
            quit(1)
            return
        if game._boss_target_bonus(milestone) != (15 if boss_index == 2 else 0):
            push_error("Boss target modifier is incorrect at level %d." % milestone)
            quit(1)
            return
        var positions: Array[String] = []
        for y in range(BOARD_SIZE):
            for x in range(BOARD_SIZE):
                if game.board[y][x] == -2:
                    positions.append("%d,%d" % [x, y])
        formation_signatures.append(",".join(positions))
        if positions.size() < 2 or not game._find_matches().is_empty() or not game._board_has_valid_move():
            push_error("Boss level %d must have blockers, a clean board and a legal move." % milestone)
            quit(1)
            return
        previous_boss_index = boss_index
    for i in range(1, formation_signatures.size()):
        if formation_signatures[i - 1] == formation_signatures[i]:
            push_error("Consecutive boss levels must use distinct authored blocker formations.")
            quit(1)
            return

    # Automatic dead-board recovery must preserve earned special Sugar pieces.
    game.board = []
    for y in range(BOARD_SIZE):
        var dead_row: Array = []
        for x in range(BOARD_SIZE):
            dead_row.append(0)
        game.board.append(dead_row)
    game.board[0][0] = -2
    game.specials.clear()
    game.specials[Vector2i(1, 1)] = "striped"
    game.specials[Vector2i(2, 2)] = "crystal_bomb"
    var saved_special_kinds: Array[String] = ["striped", "crystal_bomb"]
    game.specials.clear()
    game.board[0][1] = 1
    game._restore_special_pieces(saved_special_kinds)
    if game.specials.size() != 2:
        push_error("Board recovery must preserve all earned special Sugar pieces.")
        quit(1)
        return
    for restored_position in game.specials:
        if game.board[restored_position.y][restored_position.x] < 0:
            push_error("Restored special Sugar must never be placed on a blocker or empty cell.")
            quit(1)
            return

    # Recovery fallback must produce a clean board with at least one legal move.
    game.board = []
    for y in range(BOARD_SIZE):
        var recovery_row: Array = []
        for x in range(BOARD_SIZE):
            recovery_row.append(-1 if (x == 4 and y == 4) else -2 if (x == 0 and y == 0) else 0)
        game.board.append(recovery_row)
    game.specials.clear()
    if not game._force_playable_board() or not game._find_matches().is_empty() or not game._board_has_valid_move():
        push_error("Board recovery must rebuild a match-free board with a legal move even around blockers and empty cells.")
        quit(1)
        return

    # Match detection must find horizontal and vertical runs, but never count blockers.
    game.board = []
    for y in range(BOARD_SIZE):
        var row: Array = []
        for x in range(BOARD_SIZE):
            row.append((x + y * 2) % 6)
        game.board.append(row)
    game.board[0][0] = 3
    game.board[0][1] = 3
    game.board[0][2] = 3
    game.board[1][4] = 5
    game.board[2][4] = 5
    game.board[3][4] = 5
    game.board[4][4] = -2
    var matches: Dictionary = game._find_matches()
    if matches.size() != 7 or matches.has(Vector2i(4, 4)):
        push_error("Match detection must identify both runs and ignore stone blockers.")
        quit(1)
        return

    # Match detection must also split runs around empty slots and blockers.
    game.board = []
    for y in range(BOARD_SIZE):
        var gap_row: Array = []
        for x in range(BOARD_SIZE):
            gap_row.append((x + y * 2) % 6)
        game.board.append(gap_row)
    game.board[0][0] = 2
    game.board[0][1] = 2
    game.board[0][2] = -1
    game.board[0][3] = 2
    game.board[0][4] = 2
    game.board[0][5] = -2
    game.board[0][6] = 2
    game.board[0][7] = 2
    game.board[0][8] = 2
    var split_matches: Dictionary = game._find_matches()
    if split_matches.size() != 3 or not split_matches.has(Vector2i(6, 0)) or not split_matches.has(Vector2i(8, 0)) or split_matches.has(Vector2i(0, 0)):
        push_error("Match detection must not join pairs across empty slots or stone blockers, and must still detect a valid run after them.")
        quit(1)
        return

    # Gravity must preserve blocker barriers instead of moving Sugar through them.
    game.board = []
    for y in range(BOARD_SIZE):
        var row: Array = []
        for x in range(BOARD_SIZE):
            row.append(-1)
        game.board.append(row)
    game.specials.clear()
    game.board[4][0] = -2
    game.board[2][0] = 2
    game.specials[Vector2i(0, 2)] = "striped"
    game.board[7][0] = 4
    game._collapse_columns()
    if game.board[4][0] != -2 or game.board[BOARD_SIZE - 1][0] != 4 or game.board[3][0] != 2:
        push_error("Segmented gravity must keep blockers fixed and settle Sugar within its segment.")
        quit(1)
        return
    if game.specials.size() != 1 or game.specials.get(Vector2i(0, 3), "") != "striped":
        push_error("Segmented gravity must move special Sugar metadata with its tile and clear the old coordinate.")
        quit(1)
        return

    # Special-to-special swaps have distinct combo footprints.
    game.board = []
    for y in range(BOARD_SIZE):
        var combo_row: Array = []
        for x in range(BOARD_SIZE):
            combo_row.append((x + y) % 6)
        game.board.append(combo_row)
    game.specials.clear()
    var combo_a := Vector2i(2, 2)
    var combo_b := Vector2i(3, 2)
    game.specials[combo_a] = "rainbow"
    game.specials[combo_b] = "rainbow"
    var double_rainbow: Dictionary = game._special_combo_forced(combo_a, combo_b)
    if double_rainbow.size() != BOARD_SIZE * BOARD_SIZE:
        push_error("Rainbow + Rainbow must clear every playable cell on a full board.")
        quit(1)
        return

    game.board[0][0] = -2
    var double_rainbow_with_blocker: Dictionary = game._special_combo_forced(combo_a, combo_b)
    if double_rainbow_with_blocker.size() != BOARD_SIZE * BOARD_SIZE - 1 or double_rainbow_with_blocker.has(Vector2i(0, 0)):
        push_error("Rainbow + Rainbow must clear all Sugar while respecting stone blockers.")
        quit(1)
        return
    game.board[0][0] = 0

    game.specials.clear()
    game.specials[combo_a] = "rainbow"
    game.specials[combo_b] = "striped"
    var rainbow_stripe: Dictionary = game._special_combo_forced(combo_a, combo_b)
    var expected_colour: int = game.board[combo_b.y][combo_b.x]
    for y in range(BOARD_SIZE):
        for x in range(BOARD_SIZE):
            if game.board[y][x] == expected_colour and not rainbow_stripe.has(Vector2i(x, y)):
                push_error("Rainbow + special must target every Sugar piece of the partner's colour.")
                quit(1)
                return

    game.specials.clear()
    game.specials[combo_a] = "fire"
    game.specials[combo_b] = "fire"
    var double_fire: Dictionary = game._special_combo_forced(combo_a, combo_b)
    if double_fire.size() < 25:
        push_error("Fire + Fire must create overlapping expanded sugar bursts.")
        quit(1)
        return
    game.board[0][0] = -2
    var double_fire_with_blocker: Dictionary = game._special_combo_forced(combo_a, combo_b)
    if double_fire_with_blocker.has(Vector2i(0, 0)):
        push_error("Fire + Fire must respect stone blockers.")
        quit(1)
        return
    game.board[0][0] = 0

    game.specials.clear()
    game.specials[combo_a] = "magic_star"
    game.specials[combo_b] = "magic_star"
    game.board[0][0] = -2
    var double_magic_star: Dictionary = game._special_combo_forced(combo_a, combo_b)
    if double_magic_star.size() != BOARD_SIZE * BOARD_SIZE - 1 or double_magic_star.has(Vector2i(0, 0)):
        push_error("Magic Star + Magic Star must sweep the whole board while preserving blockers.")
        quit(1)
        return
    game.board[0][0] = 0

    game.specials.clear()
    game.specials[combo_a] = "crystal_bomb"
    game.specials[combo_b] = "crystal_bomb"
    var double_crystal_bomb: Dictionary = game._special_combo_forced(combo_a, combo_b)
    if double_crystal_bomb.size() < 25:
        push_error("Adjacent Crystal Bomb + Crystal Bomb must create a large overlapping crystal blast area.")
        quit(1)
        return
    game.board[0][0] = -2
    var double_crystal_bomb_with_blocker: Dictionary = game._special_combo_forced(combo_a, combo_b)
    if double_crystal_bomb_with_blocker.has(Vector2i(0, 0)):
        push_error("Crystal Bomb + Crystal Bomb must preserve stone blockers.")
        quit(1)
        return
    game.board[0][0] = 0

    game.specials.clear()
    game.specials[combo_a] = "striped"
    game.specials[combo_b] = "wrapped"
    var stripe_wrap: Dictionary = game._special_combo_forced(combo_a, combo_b)
    if stripe_wrap.size() != (BOARD_SIZE * 6 - 9):
        push_error("Striped + Wrapped must clear exactly three rows and three columns, without double-counting intersections.")
        quit(1)
        return

    game.specials.clear()
    game.specials[combo_a] = "wrapped"
    game.specials[combo_b] = "wrapped"
    var double_wrap: Dictionary = game._special_combo_forced(combo_a, combo_b)
    if double_wrap.size() < 25:
        push_error("Wrapped + Wrapped must create expanded crystal blasts.")
        quit(1)
        return

    game.specials.clear()
    var corner_a := Vector2i(0, 0)
    var corner_b := Vector2i(1, 0)
    game.specials[corner_a] = "wrapped"
    game.specials[corner_b] = "wrapped"
    var corner_double_wrap: Dictionary = game._special_combo_forced(corner_a, corner_b)
    if corner_double_wrap.size() != 12:
        push_error("Wrapped + Wrapped must clip blast areas safely at board edges.")
        quit(1)
        return

    game.specials.clear()
    game.specials[combo_a] = "striped"
    game.specials[combo_b] = "striped"
    var double_stripe: Dictionary = game._special_combo_forced(combo_a, combo_b)
    if double_stripe.size() != (BOARD_SIZE * 3 - 2):
        push_error("Striped + Striped must clear the shared row and both crossing columns.")
        quit(1)
        return
    for x in range(BOARD_SIZE):
        if not double_stripe.has(Vector2i(x, combo_a.y)):
            push_error("Striped + Striped must clear the shared row.")
            quit(1)
            return
    for y in range(BOARD_SIZE):
        if not double_stripe.has(Vector2i(combo_a.x, y)) or not double_stripe.has(Vector2i(combo_b.x, y)):
            push_error("Striped + Striped must clear both crossing columns.")
            quit(1)
            return

    # Special creation is based on the natural match shape, never the larger
    # clear area contributed by a special-combo blast.
    var four_match := {
        Vector2i(1, 1): true,
        Vector2i(2, 1): true,
        Vector2i(3, 1): true,
        Vector2i(4, 1): true
    }
    if game._special_kind_for_matches(four_match) != "striped":
        push_error("A natural four-piece line must create a Striped Sugar.")
        quit(1)
        return
    var five_match := four_match.duplicate()
    five_match[Vector2i(5, 1)] = true
    if game._special_kind_for_matches(five_match) != "rainbow":
        push_error("A natural five-piece line must create a Rainbow Sugar.")
        quit(1)
        return
    var cross_match := {
        Vector2i(4, 3): true,
        Vector2i(3, 3): true,
        Vector2i(5, 3): true,
        Vector2i(4, 2): true,
        Vector2i(4, 4): true
    }
    if game._special_kind_for_matches(cross_match) != "wrapped":
        push_error("A natural T/L intersection must create a Wrapped Sugar.")
        quit(1)
        return

    # Independent simultaneous matches must not be combined into a fake
    # long line or a stronger special.
    var disjoint_three_matches := {
        Vector2i(0, 0): true,
        Vector2i(1, 0): true,
        Vector2i(2, 0): true,
        Vector2i(6, 4): true,
        Vector2i(7, 4): true,
        Vector2i(8, 4): true
    }
    if game._special_kind_for_matches(disjoint_three_matches) != "":
        push_error("Two separate three-matches must not create a Fire Sugar.")
        quit(1)
        return
    var disjoint_four_matches := {
        Vector2i(0, 1): true,
        Vector2i(1, 1): true,
        Vector2i(2, 1): true,
        Vector2i(3, 1): true,
        Vector2i(5, 5): true,
        Vector2i(6, 5): true,
        Vector2i(7, 5): true,
        Vector2i(8, 5): true
    }
    if game._special_kind_for_matches(disjoint_four_matches) != "striped":
        push_error("Separate four-matches must create at most a Striped Sugar, not a larger special.")
        quit(1)
        return
    var separated_same_row := {
        Vector2i(0, 2): true,
        Vector2i(1, 2): true,
        Vector2i(2, 2): true,
        Vector2i(4, 2): true,
        Vector2i(5, 2): true,
        Vector2i(6, 2): true
    }
    if game._special_kind_for_matches(separated_same_row) != "":
        push_error("A gap between matched pieces must break a special-creation line.")
        quit(1)
        return

    var expected_specials := {
        4: "striped",
        5: "rainbow",
        6: "fire",
        7: "lightning",
        8: "crystal_bomb",
        9: "magic_star"
    }
    for line_length in range(4, 10):
        var long_line := {}
        for x in range(line_length):
            long_line[Vector2i(x, 0)] = true
        if game._special_kind_for_matches(long_line) != expected_specials[line_length]:
            push_error("A contiguous %d-piece line must create %s." % [line_length, expected_specials[line_length]])
            quit(1)
            return

    # Special Sugar can be swapped directly even when no normal match is formed.
    game.board = []
    for y in range(BOARD_SIZE):
        var special_move_row: Array = []
        for x in range(BOARD_SIZE):
            special_move_row.append((x + y * 2) % 6)
        game.board.append(special_move_row)
    game.specials.clear()
    var special_move_a := Vector2i(0, 0)
    var special_move_b := Vector2i(1, 0)
    game.specials[special_move_a] = "striped"
    game.specials[special_move_b] = "wrapped"
    var rainbow_hint_a := Vector2i(4, 4)
    var rainbow_hint_b := Vector2i(5, 4)
    game.specials[rainbow_hint_a] = "rainbow"
    game.specials[rainbow_hint_b] = "rainbow"
    if not game._find_matches().is_empty():
        push_error("Special-swap test board must begin without ordinary matches.")
        quit(1)
        return
    if not game._board_has_valid_move():
        push_error("Adjacent special Sugar pieces must count as a legal direct swap.")
        quit(1)
        return

    if not game._is_hint_swap_valid(special_move_a, special_move_b):
        push_error("Sparky's hint finder must recognize adjacent special Sugar swaps.")
        quit(1)
        return
    var best_special_hint: Array[Vector2i] = game._best_hint_swap()
    if best_special_hint.size() != 2 or best_special_hint[0] != rainbow_hint_a or best_special_hint[1] != rainbow_hint_b:
        push_error("Sparky must prioritize the strongest Rainbow + Rainbow combo over weaker special pairs.")
        quit(1)
        return
    if game._is_hint_swap_valid(special_move_a, Vector2i(3, 0)):
        push_error("Hint finder must not recommend a non-adjacent special swap.")
        quit(1)
        return
    game.board[0][1] = -2
    if game._is_hint_swap_valid(special_move_a, special_move_b):
        push_error("Hint finder must reject a special swap blocked by stone.")
        quit(1)
        return
    game.board[0][1] = -1
    if game._is_hint_swap_valid(special_move_a, special_move_b):
        push_error("Hint finder must reject stale specials sitting on empty cells.")
        quit(1)
        return
    game.board[0][1] = 1
    if game._is_hint_swap_valid(Vector2i(-1, 0), special_move_b):
        push_error("Hint finder must reject out-of-bounds coordinates.")
        quit(1)
        return

    # Dead-board recovery must produce a match-free board with a legal swap.
    game.board = []
    for y in range(BOARD_SIZE):
        var recovery_row: Array = []
        for x in range(BOARD_SIZE):
            recovery_row.append((x + y * 2) % 6)
        game.board.append(recovery_row)
    game.board[0][0] = -2
    game.specials[Vector2i(4, 4)] = "striped"
    if not game._force_playable_board():
        push_error("Dead-board recovery must construct a legal move when a clear 3x2 area exists.")
        quit(1)
        return
    if not game._find_matches().is_empty() or not game._board_has_valid_move() or not game.specials.is_empty():
        push_error("Recovered board must be match-free, playable and free of stale special positions.")
        quit(1)
        return

    # A successful shuffle must retain special Sugar pieces and their types,
    # even though their board positions may change.
    game.board = []
    for y in range(BOARD_SIZE):
        var shuffle_row: Array = []
        for x in range(BOARD_SIZE):
            shuffle_row.append((x + y * 2) % 6)
        game.board.append(shuffle_row)
    game.specials.clear()
    game.specials[Vector2i(2, 2)] = "crystal_bomb"
    game.specials[Vector2i(7, 7)] = "magic_star"
    if not game._try_shuffle_board():
        push_error("Shuffle should produce a playable layout on an open board.")
        quit(1)
        return
    var retained_special_types: Array[String] = []
    for special_cell in game.specials:
        retained_special_types.append(str(game.specials[special_cell]))
    if retained_special_types.size() != 2 or not retained_special_types.has("crystal_bomb") or not retained_special_types.has("magic_star"):
        push_error("Successful shuffle must preserve every special Sugar type.")
        quit(1)
        return
    if not game._find_matches().is_empty() or not game._board_has_valid_move():
        push_error("Shuffled board must remain match-free and playable.")
        quit(1)
        return

    # A shuffle that cannot make a fully blocked board playable must roll back
    # both the board and its special-piece map instead of leaving partial changes.
    game.board = []
    for y in range(BOARD_SIZE):
        var blocked_row: Array = []
        for x in range(BOARD_SIZE):
            blocked_row.append(-2)
        game.board.append(blocked_row)
    game.specials.clear()
    var retained_special := Vector2i(3, 3)
    game.specials[retained_special] = "magic_star"
    var original_blocked_board: Array = game.board.duplicate(true)
    var original_special_map: Dictionary = game.specials.duplicate(true)
    if game._try_shuffle_board():
        push_error("Shuffle must fail cleanly when blockers leave no playable area.")
        quit(1)
        return
    if game.board != original_blocked_board or game.specials != original_special_map:
        push_error("Failed shuffle must restore the exact original board and special map.")
        quit(1)
        return

    # Adaptive coaching appears after ten failed attempts, but not before.
    game.failed_attempts = 9
    if game._should_show_adaptive_hint():
        push_error("Adaptive hint must stay hidden before the tenth failed attempt.")
        quit(1)
        return
    game.failed_attempts = 10
    if not game._should_show_adaptive_hint():
        push_error("Adaptive hint must appear at ten failed attempts.")
        quit(1)
        return
    game.failed_attempts = 0
    if game._should_show_adaptive_hint():
        push_error("Adaptive hint should reset after a level is cleared.")
        quit(1)
        return

    # Endless-level objectives must scale gently and remain bounded through level 5,000.
    if game._level_target_for_level(1) != 24 or game._level_target_for_level(1, true) != 15:
        push_error("Starting-level collection targets must preserve the agreed baseline.")
        quit(1)
        return
    if game._level_target_for_level(1000) != 45 or game._level_target_for_level(5000) != 65:
        push_error("Normal collection targets must scale predictably and stay beatable in late game.")
        quit(1)
        return
    if game._level_target_for_level(5000, true) != 45:
        push_error("Colour-specific collection targets must remain bounded in late game.")
        quit(1)
        return
    if game._level_target_for_level(1000) <= game._level_target_for_level(100, true):
        push_error("Late-game normal objectives should remain more demanding than early colour goals.")
        quit(1)
        return

    # Booster access must match the agreed progression milestones exactly.
    var booster_checks := [
        ["shuffle", 19, false], ["shuffle", 20, true],
        ["hammer", 49, false], ["hammer", 50, true],
        ["rainbow", 99, false], ["rainbow", 100, true],
        ["nova", 249, false], ["nova", 250, true]
    ]
    for check in booster_checks:
        if game._is_booster_unlocked(str(check[0]), int(check[1])) != bool(check[2]):
            push_error("%s booster unlock boundary is incorrect at level %d." % [check[0], check[1]])
            quit(1)
            return


    game.level = 1
    game.rainbow_unlocked = false
    game.nova_unlocked = false
    var early_booster_roadmap: String = game._booster_progress_text()
    if not early_booster_roadmap.contains("Shuffle unlocks in 19 levels") or not early_booster_roadmap.contains("Crystal Nova unlocks in 249 levels"):
        push_error("Early-game booster roadmap must show accurate remaining levels for every locked booster.")
        quit(1)
        return
    game.level = 100
    game.rainbow_unlocked = true
    game.booster_counts["rainbow"] = 2
    var rainbow_roadmap: String = game._booster_progress_text()
    if not rainbow_roadmap.contains("Rainbow Burst ready • 2 available") or not rainbow_roadmap.contains("Crystal Nova unlocks in 150 levels"):
        push_error("Booster roadmap must distinguish an unlocked inventory from a future milestone.")
        quit(1)
        return


    game.music_enabled = true
    game.sfx_enabled = false
    if game._audio_settings_summary() != "Music: ON • Sound Effects: OFF":
        push_error("Settings summary must reflect the persisted music and sound-effect preferences.")
        quit(1)
        return
    game.music_enabled = false
    game.sfx_enabled = true
    if game._audio_settings_summary() != "Music: OFF • Sound Effects: ON":
        push_error("Settings summary must update immediately when audio preferences change.")
        quit(1)
        return
    game.music_enabled = true
    game.sfx_enabled = true

    # Boss identity is fixed for a world and changes at the next 100-level stage.
    var boss_expectations := [
        [5, 0, 0, 0],
        [10, 0, 0, 0],
        [15, 0, 0, 0],
        [20, 0, 0, 0],
        [25, 0, 0, 0],
        [30, 0, 0, 0],
        [105, 1, 3, 0],
        [115, 1, 3, 0],
        [205, 2, 0, 15],
        [215, 2, 0, 15]
    ]
    for boss_check in boss_expectations:
        var boss_level := int(boss_check[0])
        if game._boss_index_for_level(boss_level) != int(boss_check[1]):
            push_error("Boss rotation is incorrect at level %d." % boss_level)
            quit(1)
            return
        if game._boss_move_penalty(boss_level) != int(boss_check[2]):
            push_error("Boss move penalty is incorrect at level %d." % boss_level)
            quit(1)
            return
        if game._boss_target_bonus(boss_level) != int(boss_check[3]):
            push_error("Boss target bonus is incorrect at level %d." % boss_level)
            quit(1)
            return
    if game._boss_index_for_level(4) != -1 or game._boss_extra_obstacles(5) != 0 or game._boss_extra_obstacles(20) != 3:
        push_error("Boss obstacle reinforcement must only apply to Choco Doom at obstacle-capable levels.")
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

    # Corrupt or edited local saves must not create invalid progression or inventory.
    game.unlocked_level = 99999
    game.level = 7000
    game.coins = -25
    game.gems = -2
    game.stars = -1
    game.booster_counts["shuffle"] = -4
    game.owned_outfits = (1 << 20) - 1
    game.owned_accessories = (1 << 25) - 1
    game.equipped_outfit = 11
    game.equipped_accessory = 19
    game._sanitize_progress()
    if game.unlocked_level != 5000 or game.level != 5000:
        push_error("Save sanitization must clamp progression to the supported level cap.")
        quit(1)
        return
    if game.coins != 0 or game.gems != 0 or game.stars != 0 or game.booster_counts["shuffle"] != 0:
        push_error("Save sanitization must prevent negative wallet and booster balances.")
        quit(1)
        return
    if game.owned_outfits != ((1 << 12) - 1) or game.owned_accessories != ((1 << 20) - 1):
        push_error("Save sanitization must mask wardrobe ownership to real items.")
        quit(1)
        return

    # Booster eligibility must reject inactive, locked, empty-inventory and
    # targetless targeted boosters before any game state can be mutated.
    if game._booster_can_be_used("shuffle", 20, 1, false, true, true) != true:
        push_error("Shuffle should be usable without a selected target at its unlock level.")
        quit(1)
        return
    if game._booster_can_be_used("hammer", 50, 1, false, true, true):
        push_error("Hammer must require a valid selected Sugar target.")
        quit(1)
        return
    if game._booster_can_be_used("hammer", 50, 1, true, true, false) or game._booster_can_be_used("hammer", 50, 0, true, true, true):
        push_error("Inactive gameplay or empty inventory must reject booster use.")
        quit(1)
        return
    if game._booster_can_be_used("rainbow", 99, 1, true, true, true) or game._booster_can_be_used("nova", 249, 1, true, true, true):
        push_error("Power boosters must reject use before their unlock milestones.")
        quit(1)
        return
    if game._booster_can_be_used("hammer", 50, 1, true, false, true):
        push_error("A booster marked unavailable by its unlock flag must be rejected.")
        quit(1)
        return

    # Booster targets must be real Sugar cells: empty slots, blockers and
    # out-of-range selections must never be treated as usable targets.
    game.board = []
    for y in range(BOARD_SIZE):
        var validation_row: Array = []
        for x in range(BOARD_SIZE):
            validation_row.append(0)
        game.board.append(validation_row)
    if not game._is_valid_sugar_cell(Vector2i(0, 0)) or not game._is_valid_sugar_cell(Vector2i(8, 8)):
        push_error("Booster target validation must accept Sugar cells at board boundaries.")
        quit(1)
        return
    game.board[4][4] = -1
    game.board[5][5] = -2
    if game._is_valid_sugar_cell(Vector2i(4, 4)) or game._is_valid_sugar_cell(Vector2i(5, 5)):
        push_error("Booster target validation must reject empty cells and stone blockers.")
        quit(1)
        return
    if game._is_valid_sugar_cell(Vector2i(-1, 0)) or game._is_valid_sugar_cell(Vector2i(10, 0)) or game._is_valid_sugar_cell(Vector2i(0, 10)):
        push_error("Booster target validation must reject out-of-range coordinates.")
        quit(1)
        return

    # Cell callbacks must safely ignore stale or out-of-range coordinates.
    game.game_active = true
    game.moves = 10
    game.selected = Vector2i(-1, -1)
    game._on_cell_pressed(-1, 0)
    game._on_cell_pressed(10, 0)
    game._on_cell_pressed(0, -1)
    game._on_cell_pressed(0, 10)
    if game.selected != Vector2i(-1, -1):
        push_error("Out-of-range cell callbacks must be ignored without changing the selection.")
        quit(1)
        return
    game.game_active = false

    # Daily reward streak calculation must be idempotent for the same day,
    # increment only for consecutive local days, and restart after a missed day.
    game.daily_streak = 4
    game.last_daily_day = 200
    if game._daily_reward_streak_for_claim(200) != -1:
        push_error("Daily reward helper must reject a duplicate same-day claim.")
        quit(1)
        return
    if game._daily_reward_streak_for_claim(199) != -1:
        push_error("Daily reward helper must reject claims after the device date moves backwards.")
        quit(1)
        return
    if game._daily_reward_streak_for_claim(201) != 5:
        push_error("Daily reward streak must increment after a consecutive day.")
        quit(1)
        return
    if game._daily_reward_streak_for_claim(203) != 1:
        push_error("Daily reward streak must restart after a missed day.")
        quit(1)
        return

    game.daily_streak = 36500
    if game._daily_reward_streak_for_claim(201) != 36500:
        push_error("Daily reward streak progression must remain within its supported maximum.")
        quit(1)
        return
    game.daily_streak = 4

    if game._daily_reward_coins_for_streak(1) != 125 or game._daily_reward_coins_for_streak(7) != 275:
        push_error("Daily reward coin payout must scale by 25 coins per streak day.")
        quit(1)
        return

    if game._daily_reward_coins_for_streak(999999999) != 912600:
        push_error("Daily reward payout must clamp extreme streak values to prevent integer overflow.")
        quit(1)
        return
    game.daily_streak = 999999999
    game._sanitize_progress()
    if game.daily_streak != 36500:
        push_error("Save sanitization must clamp corrupted daily streaks to a safe lifetime range.")
        quit(1)
        return
    game.coins = 9999999999
    game.gems = -100
    game.stars = 9999999999
    game.failed_attempts = 999999999
    game.booster_counts["shuffle"] = 999999999
    game.booster_counts["hammer"] = -50
    game._sanitize_progress()
    if game.coins != 2000000000 or game.gems != 0 or game.stars != 2000000000 or game.failed_attempts != 1000000:
        push_error("Save sanitization must clamp corrupted wallet and failure counters.")
        quit(1)
        return
    if game.booster_counts["shuffle"] != 9999 or game.booster_counts["hammer"] != 0:
        push_error("Save sanitization must clamp booster inventories to safe supported limits.")
        quit(1)
        return
    if game._daily_reward_gem_for_streak(6) or not game._daily_reward_gem_for_streak(7) or game._daily_reward_gem_for_streak(14) != true:
        push_error("Daily reward bonus Gem must be granted on every positive seven-day streak multiple.")
        quit(1)
        return

    # Victory ratings, rewards and milestone unlocks must be deterministic.
    if game._rating_for_remaining_moves(12) != 3 or game._rating_for_remaining_moves(5) != 2 or game._rating_for_remaining_moves(4) != 1:
        push_error("Level rating boundaries must be 3 stars at 12 moves, 2 at 5, otherwise 1.")
        quit(1)
        return
    if game._level_coin_reward(3, 250) != 112 or game._level_coin_reward(2, 99) != 90 or game._level_coin_reward(1, -50) != 70:
        push_error("Level coin rewards must apply the fixed base, rating bonus and nonnegative score bonus.")
        quit(1)
        return

    game.level = 99
    game.unlocked_level = 99
    game.moves = 12
    game.score = 250
    game.coins = 0
    game.stars = 0
    game.gems = 0
    game.failed_attempts = 8
    game.rainbow_unlocked = false
    game.booster_counts["rainbow"] = 0
    game.nova_unlocked = false
    game.booster_counts["nova"] = 0
    var earned_rating: int = int(game._apply_level_victory())
    if earned_rating != 3 or game.unlocked_level != 100 or game.level != 100:
        push_error("Winning level 99 must unlock level 100 and award the correct rating.")
        quit(1)
        return
    if game.coins != 112 or game.stars != 3 or game.gems != 1 or game.failed_attempts != 0:
        push_error("A three-star victory must award the expected currencies and reset retry count.")
        quit(1)
        return
    if not game.rainbow_unlocked or game.booster_counts["rainbow"] != 1 or game.nova_unlocked:
        push_error("Reaching level 100 must grant Rainbow Burst exactly once, not Nova early.")
        quit(1)
        return

    game.level = 249
    game.unlocked_level = 249
    game.moves = 5
    game.score = 0
    game.rainbow_unlocked = true
    game.nova_unlocked = false
    game.booster_counts["nova"] = 0
    game._apply_level_victory()
    if game.unlocked_level != 250 or not game.nova_unlocked or game.booster_counts["nova"] != 1:
        push_error("Reaching level 250 must grant Crystal Nova exactly once.")
        quit(1)
        return

    game.level = 5000
    game.unlocked_level = 5000
    game.moves = 4
    game.score = 0
    game._apply_level_victory()
    if game.unlocked_level != 5000 or game.level != 5000:
        push_error("Victory at the current 5,000-level frontier must never unlock level 5,001.")
        quit(1)
        return

    # Booster unlock milestones must be exact and independent.
    var booster_boundaries := [
        {"name": "shuffle", "before": 19, "at": 20},
        {"name": "hammer", "before": 49, "at": 50},
        {"name": "rainbow", "before": 99, "at": 100},
        {"name": "nova", "before": 249, "at": 250}
    ]
    for boundary in booster_boundaries:
        if game._is_booster_unlocked(boundary.name, boundary.before):
            push_error("%s must remain locked before its milestone." % boundary.name)
            quit(1)
            return
        if not game._is_booster_unlocked(boundary.name, boundary.at):
            push_error("%s must unlock exactly at level %d." % [boundary.name, boundary.at])
            quit(1)
            return

    # Global level-cap expansion boundaries.
    game.unlocked_level = 799
    if game._level_cap() != 1000:
        push_error("The global level cap must remain 1,000 before reaching level 800.")
        quit(1)
        return
    game.unlocked_level = 800
    if game._level_cap() != 2000:
        push_error("The global level cap must expand to 2,000 at level 800.")
        quit(1)
        return
    game.unlocked_level = 1499
    if game._level_cap() != 2000:
        push_error("The global level cap must remain 2,000 before level 1,500.")
        quit(1)
        return
    game.unlocked_level = 1500
    if game._level_cap() != 5000:
        push_error("The global level cap must expand to 5,000 at level 1,500.")
        quit(1)
        return

    # Wallet rewards must clamp at the supported cap and report only the amount credited.
    game.coins = 1999999990
    game.stars = 1999999998
    game.gems = 2000000000
    var credited: Dictionary = game._add_wallet_rewards(50, 5, 3)
    if game.coins != 2000000000 or game.stars != 2000000000 or game.gems != 2000000000:
        push_error("Wallet reward grants must never exceed the supported currency cap.")
        quit(1)
        return
    if credited["coins"] != 10 or credited["stars"] != 2 or credited["gems"] != 0:
        push_error("Wallet reward results must report the exact amount credited after clamping.")
        quit(1)
        return
    game.coins = 0
    game.stars = 0
    game.gems = 0
    var normal_credit: Dictionary = game._add_wallet_rewards(70, 3, 1)
    if normal_credit != {"coins": 70, "stars": 3, "gems": 1}:
        push_error("Wallet reward grants must preserve normal rewards below the cap.")
        quit(1)
        return

    # A delayed duplicate game-state check after victory must not award twice.
    game.game_active = false
    game.collected = 30
    game.target = 30
    game.coins = 123
    game.stars = 45
    game.gems = 6
    game._check_game_state()
    if game.coins != 123 or game.stars != 45 or game.gems != 6:
        push_error("A duplicate game-state check after the level ends must not grant rewards twice.")
        quit(1)
        return

    # Pause/resume must preserve the live board, score, move count and specials.
    game.level = 37
    game.score = 2468
    game.moves = 17
    game.collected = 11
    game.target = 30
    game.target_type = 2
    game.game_active = true
    game.selected = Vector2i(4, 5)
    game.last_swap_to = Vector2i(5, 5)
    game.board = []
    for y in range(BOARD_SIZE):
        var pause_row: Array = []
        for x in range(BOARD_SIZE):
            pause_row.append((x + y) % 6)
        game.board.append(pause_row)
    game.specials.clear()
    game.specials[Vector2i(2, 3)] = "crystal_bomb"
    var paused_board: Array = game.board.duplicate(true)
    var paused_specials: Dictionary = game.specials.duplicate(true)
    game._pause_game_state()
    if game.game_active or game.selected != Vector2i(-1, -1):
        push_error("Pausing must stop input and clear the selected Sugar cell.")
        quit(1)
        return
    if game.board != paused_board or game.specials != paused_specials or game.score != 2468 or game.moves != 17 or game.collected != 11:
        push_error("Pausing must preserve the current board, special pieces and in-level progress.")
        quit(1)
        return
    game._resume_game_state()
    if not game.game_active or game.board != paused_board or game.specials != paused_specials or game.score != 2468 or game.moves != 17 or game.collected != 11:
        push_error("Resuming must restore play without rebuilding or changing the live board.")
        quit(1)
        return

    # Restarting a level must reset transient gameplay state and clear old specials.
    game.unlocked_level = 300
    game.level = 37
    game.score = 9999
    game.moves = 1
    game.collected = 29
    game.failed_attempts = 14
    game.selected = Vector2i(2, 2)
    game.last_swap_to = Vector2i(3, 2)
    game.specials[Vector2i(2, 3)] = "magic_star"
    game._reset_level_state(40)
    if game.level != 40 or game.score != 0 or game.collected != 0 or game.target_type != 3:
        push_error("Restart must reset score and collection progress and apply the selected level objective.")
        quit(1)
        return
    if game.moves != maxi(15, game._level_move_budget(40) - game._boss_move_penalty(40)) or game.target != game._level_target_for_level(40, true) + game._boss_target_bonus(40) or not game.specials.is_empty():
        push_error("Restart must recalculate moves and target and remove previous special Sugar.")
        quit(1)
        return
    if game.selected != Vector2i(-1, -1) or game.last_swap_to != Vector2i(-1, -1) or not game.game_active or game.failed_attempts != 0:
        push_error("Restart must clear selection, resume active play and reset retries when changing levels.")
        quit(1)
        return
    game.failed_attempts = 6
    game._reset_level_state(40)
    if game.failed_attempts != 6:
        push_error("Restarting the same level must not unexpectedly clear its retry history.")
        quit(1)
        return

    # Sparky's hint copy remains contextual and explicitly names the suggested swap.
    game.board = []
    for y in range(BOARD_SIZE):
        var hint_row: Array = []
        for x in range(BOARD_SIZE):
            hint_row.append((x + y) % 6)
        game.board.append(hint_row)
    game.specials.clear()
    var simple_hint: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0)]
    var hint_copy: String = game._hint_message_for_swap(simple_hint)
    if not hint_copy.contains("swap") or not hint_copy.contains("match"):
        push_error("Sparky's normal hint should explain the suggested swap and match.")
        quit(1)
        return
    game.specials[Vector2i(0, 0)] = "striped"
    var special_hint_copy: String = game._hint_message_for_swap(simple_hint)
    if not special_hint_copy.contains("special Sugar"):
        push_error("Sparky's special hint should explain special Sugar activation.")
        quit(1)
        return
    game.specials[Vector2i(1, 0)] = "wrapped"
    var combo_hint_copy: String = game._hint_message_for_swap(simple_hint)
    if not combo_hint_copy.contains("mega-blast"):
        push_error("Sparky's combo hint should celebrate combining two special pieces.")
        quit(1)
        return
    game.specials.clear()

    # Help guide should teach the mobile gesture, level objective, special pieces,
    # limited boosters, and how to reopen hints during a level.
    var help_rules: String = game._help_rules_text()
    for required_help in ["swipe", "objective", "STRIPED", "RAINBOW", "WRAPPED", "Crystal Nova", "Tap the ? button"]:
        if not help_rules.contains(required_help):
            push_error("How-to-play guide is missing a key instruction: %s" % required_help)
            quit(1)
            return


    if game._moves_status_color() != Color("#FFF8FF"):
        push_error("A comfortable move count must use the normal HUD text color.")
        quit(1)
        return
    game.moves = 7
    if game._moves_status_color() != Color("#FFE16A"):
        push_error("Seven or fewer moves must show an amber warning.")
        quit(1)
        return
    game.moves = 3
    if game._moves_status_color() != Color("#FF718B"):
        push_error("Three or fewer moves must show an urgent low-move warning.")
        quit(1)
        return
    game.moves = 30

    # Objective progress feedback stays bounded and follows the live collection counter.
    game.target = 20
    game.collected = 0
    if game._objective_progress_percent() != 0.0:
        push_error("Objective progress must begin at zero.")
        quit(1)
        return
    game.collected = 7
    if absf(game._objective_progress_percent() - 35.0) > 0.01:
        push_error("Objective progress must reflect the collected Sugar percentage.")
        quit(1)
        return
    game.collected = 25
    if game._objective_progress_percent() != 100.0:
        push_error("Objective progress must never exceed 100 percent.")
        quit(1)
        return
    game.target = 0
    if game._objective_progress_percent() != 0.0:
        push_error("An invalid zero target must not divide by zero in the progress display.")
        quit(1)
        return

    # Wallet reward inputs must be non-negative and saturate safely at the display cap.
    game.coins = 1999999990
    game.stars = 10
    game.gems = 20
    var capped_rewards: Dictionary = game._add_wallet_rewards(500, -5, 2000000000)
    if game.coins != 2000000000 or game.stars != 10 or game.gems != 2000000000:
        push_error("Wallet balances must saturate at their safe cap and reject negative rewards.")
        quit(1)
        return
    if capped_rewards["coins"] != 10 or capped_rewards["stars"] != 0 or capped_rewards["gems"] != 1999999980:
        push_error("Wallet reward receipts must report the exact amount actually credited.")
        quit(1)
        return

    # Session-save readiness must require a complete board and playable counters.
    game.board = []
    game.game_active = true
    game.session_available = false
    var empty_session_status: Dictionary = game._session_save_status()
    if empty_session_status["available"] or empty_session_status["valid"]:
        push_error("Resume session status must reject an empty board even while gameplay is flagged active.")
        quit(1)
        return
    game.board = []
    for y in range(BOARD_SIZE):
        var ready_row: Array = []
        for x in range(BOARD_SIZE):
            ready_row.append((x + y) % 6)
        game.board.append(ready_row)
    game.level = 4
    game.unlocked_level = 10
    game.moves = 20
    game.target = 30
    game.collected = 8
    game.score = 1000
    game.target_type = 2
    var ready_session_status: Dictionary = game._session_save_status()
    if not ready_session_status["available"] or not ready_session_status["valid"]:
        push_error("A complete, playable interrupted board must remain resumable.")
        quit(1)
        return
    # A resumable save must reject corrupt tile IDs and detached special metadata.
    game.board[0][0] = 999
    var invalid_tile_session_status: Dictionary = game._session_save_status()
    if invalid_tile_session_status["available"] or invalid_tile_session_status["valid"]:
        push_error("A session containing an out-of-range Sugar tile ID must not be saved.")
        quit(1)
        return
    game.board[0][0] = 0
    game.specials.clear()
    game.specials[Vector2i(BOARD_SIZE, 0)] = "rainbow"
    var invalid_special_session_status: Dictionary = game._session_save_status()
    if invalid_special_session_status["available"] or invalid_special_session_status["valid"]:
        push_error("A special Sugar outside the board must invalidate a saved session.")
        quit(1)
        return
    game.specials.clear()
    game.specials[Vector2i(0, 0)] = "unknown_power"
    var unknown_special_session_status: Dictionary = game._session_save_status()
    if unknown_special_session_status["available"] or unknown_special_session_status["valid"]:
        push_error("Unknown special Sugar metadata must invalidate a saved session.")
        quit(1)
        return
    game.specials.clear()

    game.moves = 0
    var exhausted_session_status: Dictionary = game._session_save_status()
    if exhausted_session_status["available"] or exhausted_session_status["valid"]:
        push_error("A session with no moves remaining must never be saved as resumable.")
        quit(1)
        return

    # Daily Spark reward streak must be deterministic, reject same-day repeats,
    # reset after a missed day, and grant the milestone Gem only on multiples of 7.
    game.last_daily_day = 500
    game.daily_streak = 6
    if game._daily_reward_streak_for_claim(500) != -1:
        push_error("Daily reward must reject a second claim on the same day.")
        quit(1)
        return
    if game._daily_reward_streak_for_claim(501) != 7:
        push_error("A consecutive daily claim must advance the streak to seven.")
        quit(1)
        return
    if game._daily_reward_streak_for_claim(503) != 1:
        push_error("Missing a day must reset the next daily reward streak to one.")
        quit(1)
        return
    if game._daily_reward_coins_for_streak(1) != 125 or game._daily_reward_coins_for_streak(7) != 275:
        push_error("Daily Spark coin rewards must match the displayed base-plus-streak formula.")
        quit(1)
        return
    if not game._daily_reward_gem_for_streak(7) or game._daily_reward_gem_for_streak(6) or game._daily_reward_gem_for_streak(14) != true:
        push_error("Daily Spark bonus Gems must be awarded every seventh consecutive claim.")
        quit(1)
        return

    if game._daily_gem_progress_text(6) != "💎 Next bonus Gem in 1 consecutive day" or game._daily_gem_progress_text(7) != "💎 BONUS GEM MILESTONE — DAY 7!" or game._daily_gem_progress_text(13) != "💎 Next bonus Gem in 1 consecutive day":
        push_error("Daily Spark must clearly preview the next seven-day Gem milestone.")
        quit(1)
        return

    # Save/load round-trip: every persisted player setting and inventory field
    # must survive a fresh ConfigFile read, not merely pass sanitization.
    game.unlocked_level = 777
    game.level = 654
    game.failed_attempts = 12
    game.daily_streak = 5
    game.last_daily_day = 12345
    game.coins = 4321
    game.gems = 23
    game.stars = 87
    game.booster_counts["shuffle"] = 6
    game.booster_counts["hammer"] = 7
    game.booster_counts["rainbow"] = 8
    game.booster_counts["nova"] = 9
    game.rainbow_unlocked = true
    game.nova_unlocked = true
    game.owned_outfits = (1 << 3) | 1
    game.owned_accessories = (1 << 4) | 1
    game.equipped_outfit = 3
    game.equipped_accessory = 4
    game.music_enabled = false
    game.sfx_enabled = true
    game.level = 654
    game.score = 9876
    game.moves = 14
    game.collected = 9
    game.target = 30
    game.target_type = 2
    game.game_active = true
    game.session_available = false
    game.board = []
    for y in range(BOARD_SIZE):
        var saved_row: Array = []
        for x in range(BOARD_SIZE):
            saved_row.append((x + y) % 6)
        game.board.append(saved_row)
    game.specials.clear()
    game.specials[Vector2i(2, 3)] = "crystal_bomb"
    var expected_saved_board: Array = game.board.duplicate(true)
    var expected_saved_specials: Dictionary = game.specials.duplicate(true)
    if not game._save_progress():
        push_error("A valid local progress save must report success.")
        quit(1)
        return

    game.unlocked_level = 1
    game.level = 1
    game.failed_attempts = 0
    game.daily_streak = 0
    game.last_daily_day = -1
    game.coins = 0
    game.gems = 0
    game.stars = 0
    for booster_name in game.booster_counts:
        game.booster_counts[booster_name] = 0
    game.rainbow_unlocked = false
    game.nova_unlocked = false
    game.owned_outfits = 1
    game.owned_accessories = 1
    game.equipped_outfit = 0
    game.equipped_accessory = 0
    game.music_enabled = true
    game.sfx_enabled = false
    game.game_active = false
    game.session_available = false
    game.board.clear()
    game.specials.clear()
    game._load_progress()

    if game.unlocked_level != 777 or game.level != 654 or game.failed_attempts != 12:
        push_error("Save/load round-trip must restore progression and retry state.")
        quit(1)
        return
    if game.daily_streak != 5 or game.last_daily_day != 12345:
        push_error("Save/load round-trip must restore daily reward streak state.")
        quit(1)
        return
    if game.coins != 4321 or game.gems != 23 or game.stars != 87:
        push_error("Save/load round-trip must restore all wallet currencies.")
        quit(1)
        return
    if game.booster_counts["shuffle"] != 6 or game.booster_counts["hammer"] != 7 or game.booster_counts["rainbow"] != 8 or game.booster_counts["nova"] != 9:
        push_error("Save/load round-trip must restore every booster inventory count.")
        quit(1)
        return
    if not game.rainbow_unlocked or not game.nova_unlocked:
        push_error("Save/load round-trip must restore power booster unlock flags.")
        quit(1)
        return
    if game.owned_outfits != ((1 << 3) | 1) or game.owned_accessories != ((1 << 4) | 1) or game.equipped_outfit != 3 or game.equipped_accessory != 4:
        push_error("Save/load round-trip must restore wardrobe ownership and equipped items.")
        quit(1)
        return
    if game.music_enabled or not game.sfx_enabled:
        push_error("Save/load round-trip must restore audio preferences.")
        quit(1)
        return
    if not game.session_available or game.board != expected_saved_board or game.specials != expected_saved_specials:
        push_error("Save/load round-trip must restore an interrupted board and its special Sugar pieces.")
        quit(1)
        return
    if game.score != 9876 or game.moves != 14 or game.collected != 9 or game.target != 30 or game.target_type != 2:
        push_error("Interrupted-session restore must preserve score, moves, target and objective progress.")
        quit(1)
        return
    var save_absolute_path := ProjectSettings.globalize_path("user://sugar_spark_progress.cfg")
    if FileAccess.file_exists(save_absolute_path):
        DirAccess.remove_absolute(save_absolute_path)

    # A damaged interrupted-session payload must be ignored without losing
    # the independently stored level progress and wallet.
    var damaged_save := ConfigFile.new()
    damaged_save.set_value("progress", "unlocked_level", 777)
    damaged_save.set_value("wallet", "coins", 4321)
    damaged_save.set_value("session", "available", true)
    damaged_save.set_value("session", "board", [["not-a-sugar-piece"]])
    if damaged_save.save("user://sugar_spark_progress.cfg") != OK:
        push_error("Corruption recovery test could not create its damaged save fixture.")
        quit(1)
        return
    game._load_progress()
    if game.session_available or game.unlocked_level != 777 or game.coins != 4321:
        push_error("A malformed saved board must disable Resume while preserving valid player progress.")
        quit(1)
        return
    if FileAccess.file_exists(save_absolute_path):
        DirAccess.remove_absolute(save_absolute_path)

    # Reject an exhausted saved session (zero moves) from the Resume action.
    var exhausted_save := ConfigFile.new()
    exhausted_save.set_value("progress", "unlocked_level", 777)
    exhausted_save.set_value("wallet", "coins", 4321)
    exhausted_save.set_value("session", "available", true)
    var exhausted_board: Array = []
    for y in range(BOARD_SIZE):
        var exhausted_row: Array = []
        for x in range(BOARD_SIZE):
            exhausted_row.append((x + y) % 6)
        exhausted_board.append(exhausted_row)
    exhausted_save.set_value("session", "board", exhausted_board)
    exhausted_save.set_value("session", "level", 654)
    exhausted_save.set_value("session", "moves", 0)
    exhausted_save.set_value("session", "target", 30)
    exhausted_save.set_value("session", "collected", 9)
    exhausted_save.set_value("session", "score", 9876)
    exhausted_save.set_value("session", "target_type", 2)
    exhausted_save.set_value("session", "specials", [])
    if exhausted_save.save("user://sugar_spark_progress.cfg") != OK:
        push_error("Exhausted-session fixture could not be saved.")
        quit(1)
        return
    game._load_progress()
    if game.session_available or game.unlocked_level != 777 or game.coins != 4321:
        push_error("Zero-move session must disable Resume without losing saved wallet or progression.")
        quit(1)
        return
    if FileAccess.file_exists(save_absolute_path):
        DirAccess.remove_absolute(save_absolute_path)


    # A structurally valid board with an out-of-range special coordinate must not resume.
    var invalid_special_save := ConfigFile.new()
    invalid_special_save.set_value("progress", "unlocked_level", 777)
    invalid_special_save.set_value("wallet", "coins", 4321)
    invalid_special_save.set_value("session", "available", true)
    var guarded_board: Array = []
    for y in range(BOARD_SIZE):
        var guarded_row: Array = []
        for x in range(BOARD_SIZE):
            guarded_row.append((x + y) % 6)
        guarded_board.append(guarded_row)
    invalid_special_save.set_value("session", "board", guarded_board)
    invalid_special_save.set_value("session", "level", 654)
    invalid_special_save.set_value("session", "moves", 14)
    invalid_special_save.set_value("session", "target", 30)
    invalid_special_save.set_value("session", "collected", 9)
    invalid_special_save.set_value("session", "score", 9876)
    invalid_special_save.set_value("session", "target_type", 2)
    invalid_special_save.set_value("session", "specials", [{"x": 10, "y": 3, "kind": "striped"}])
    if invalid_special_save.save("user://sugar_spark_progress.cfg") != OK:
        push_error("Invalid-special fixture could not be saved.")
        quit(1)
        return
    game._load_progress()
    if game.session_available or game.unlocked_level != 777 or game.coins != 4321:
        push_error("An out-of-range special coordinate must disable Resume while preserving valid progress.")
        quit(1)
        return
    if FileAccess.file_exists(save_absolute_path):
        DirAccess.remove_absolute(save_absolute_path)

    # Objective counters must be internally consistent before a saved session is resumed.
    var invalid_objective_save := ConfigFile.new()
    invalid_objective_save.set_value("progress", "unlocked_level", 777)
    invalid_objective_save.set_value("session", "available", true)
    invalid_objective_save.set_value("session", "board", guarded_board)
    invalid_objective_save.set_value("session", "level", 654)
    invalid_objective_save.set_value("session", "moves", 14)
    invalid_objective_save.set_value("session", "target", 30)
    invalid_objective_save.set_value("session", "collected", 31)
    invalid_objective_save.set_value("session", "score", 9876)
    invalid_objective_save.set_value("session", "target_type", 2)
    invalid_objective_save.set_value("session", "specials", [])
    if invalid_objective_save.save("user://sugar_spark_progress.cfg") != OK:
        push_error("Invalid-objective fixture could not be saved.")
        quit(1)
        return
    game._load_progress()
    if game.session_available or game.unlocked_level != 777:
        push_error("A saved objective already beyond its target must not be offered as a resumable level.")
        quit(1)
        return
    if FileAccess.file_exists(save_absolute_path):
        DirAccess.remove_absolute(save_absolute_path)

    # Empty cells created during a cascade are never selectable or swappable.
    game.board = []
    for y in range(BOARD_SIZE):
        var hole_row: Array = []
        for x in range(BOARD_SIZE):
            hole_row.append((x + y) % 6)
        game.board.append(hole_row)
    game.board[2][2] = -1
    game.game_active = true
    game.selected = Vector2i(-1, -1)
    game.message_label = Label.new()
    game._on_cell_pressed(2, 2)
    if game.selected != Vector2i(-1, -1) or not game.message_label.text.contains("space is empty"):
        push_error("Empty board spaces must not become selectable Sugar pieces.")
        quit(1)
        return

    # Resume is offered only for a complete, internally consistent saved board.
    game.board = []
    for y in range(BOARD_SIZE):
        var resumable_row: Array = []
        for x in range(BOARD_SIZE):
            resumable_row.append((x + y) % 6)
        game.board.append(resumable_row)
    game.level = 654
    game.unlocked_level = 777
    game.moves = 14
    game.target = 30
    game.collected = 9
    game.score = 9876
    game.target_type = 2
    game.session_available = true
    if not game._can_resume_saved_game():
        push_error("A complete saved level must remain eligible for Resume.")
        quit(1)
        return
    game.board[0].pop_back()
    if game._can_resume_saved_game():
        push_error("Resume must reject a saved board with a malformed row.")
        quit(1)
        return
    game.session_available = false

    # Pause/resume state must preserve the active level and board data while
    # clearing stale selection, as Android hardware Back uses this path.
    game.level = 654
    game.score = 9876
    game.moves = 14
    game.collected = 9
    game.game_active = true
    game.selected = Vector2i(2, 3)
    game._pause_game_state()
    if game.game_active or game.selected != Vector2i(-1, -1):
        push_error("Pause state must stop gameplay and clear stale cell selection.")
        quit(1)
        return
    if game.level != 654 or game.score != 9876 or game.moves != 14 or game.collected != 9:
        push_error("Pausing must preserve current level progress, score, moves, and objective count.")
        quit(1)
        return
    game._resume_game_state()
    if not game.game_active or game.selected != Vector2i(-1, -1):
        push_error("Resume state must reactivate gameplay with no stale cell selected.")
        quit(1)
        return

    # Android app lifecycle pause must save and freeze a live session without
    # trying to rebuild UI while the OS is suspending rendering.
    game.game_active = true
    game.session_available = false
    game.application_pause_pending = false
    game.selected = Vector2i(4, 4)
    game._handle_application_pause()
    if game.game_active or game.selected != Vector2i(-1, -1) or not game.session_available or not game.application_pause_pending:
        push_error("Android backgrounding must freeze gameplay, preserve the session and defer pause UI restoration.")
        quit(1)
        return
    if not game._consume_application_pause() or game.application_pause_pending or game._consume_application_pause():
        push_error("Android resume must consume a pending lifecycle pause exactly once.")
        quit(1)
        return
    var lifecycle_save_path := ProjectSettings.globalize_path("user://sugar_spark_progress.cfg")
    if FileAccess.file_exists(lifecycle_save_path):
        DirAccess.remove_absolute(lifecycle_save_path)

    if not game._sugar_piece_tooltip(0).contains("AZURE Sugar crystal") or not game._sugar_piece_tooltip(4, "rainbow").contains("clears a colour") or not game._sugar_piece_tooltip(-2).contains("Stone blocker"):
        push_error("Sugar crystal tooltips must describe normal, special and blocked cells clearly.")
        quit(1)
        return
    if game._chapter_banner_text(1) != "SUGAR VALLEY • CHAPTER 1: Sparkling Meadow" or not game._chapter_banner_text(101).contains("CHAPTER 2: Crystal Caves") or not game._chapter_banner_text(5001).contains("CHAPTER 51: Moonlit Sugar"):
        push_error("Sugar Valley chapter banners must scale across the expanding level cap.")
        quit(1)
        return
    if game._moves_pressure_text(30) != "STEADY" or game._moves_pressure_text(7) != "CAREFUL" or game._moves_pressure_text(3) != "CRITICAL" or game._moves_pressure_text(0) != "CRITICAL":
        push_error("Move-pressure labels must transition at the HUD warning thresholds.")
        quit(1)
        return
    if game._objective_type_name(-1) != "ANY SUGAR" or game._objective_type_name(0) != "AZURE SUGAR" or game._objective_type_name(5) != "CORAL SUGAR" or game._objective_type_name(99) != "ANY SUGAR":
        push_error("Objective type names must remain readable and safely handle invalid indices.")
        quit(1)
        return
    if not game._combo_feedback_text(1, 120).contains("SWEET CASCADE") or not game._combo_feedback_text(3, 240).contains("SUGAR RUSH") or not game._combo_feedback_text(5, 900).contains("MEGA SUGAR RUSH") or game._combo_feedback_text(2, -5).contains("-5"):
        push_error("Combo feedback must escalate by chain size and clamp negative score text.")
        quit(1)
        return
    var boss_info_5: Dictionary = game._boss_encounter_info(5)
    var boss_info_10: Dictionary = game._boss_encounter_info(10)
    var boss_info_15: Dictionary = game._boss_encounter_info(15)
    if not boss_info_5["is_boss"] or boss_info_5["name"] != "Choco Doom" or boss_info_10["name"] != "Jelly Jinx" or boss_info_15["name"] != "Lord Licorice" or game._boss_encounter_info(4)["is_boss"]:
        push_error("Boss encounter guidance must cycle the three villains only on milestone levels.")
        quit(1)
        return
    if game._adaptive_hint_text(0).contains("extra help") or not game._adaptive_hint_text(10).contains("extra help") or not game._adaptive_hint_text(15).contains("champion tip"):
        push_error("Adaptive hints must become more actionable as repeated failures rise.")
        quit(1)
        return
    if not game._daily_streak_status_text(0).contains("Start your daily") or not game._daily_streak_status_text(7).contains("milestone reached") or not game._daily_streak_status_text(6).contains("1 more day") or not game._daily_streak_status_text(36501).contains("36500 days"):
        push_error("Daily streak guidance must cover a fresh start, milestone, countdown and bounded maximum.")
        quit(1)
        return
    if game._wardrobe_status_text(true, true, 250) != "✓ EQUIPPED" or game._wardrobe_status_text(true, false, 250) != "OWNED • TAP TO WEAR" or game._wardrobe_status_text(false, false, -1) != "UNLOCK • 0 COINS":
        push_error("Wardrobe status labels must be consistent and clamp invalid prices.")
        quit(1)
        return
    game.board = []
    for y in range(BOARD_SIZE):
        var clean_board_row: Array = []
        for x in range(BOARD_SIZE):
            clean_board_row.append((x + y) % 6)
        game.board.append(clean_board_row)
    if not game._board_has_no_start_matches():
        push_error("A clean alternating board must pass the no-start-match quality check.")
        quit(1)
        return
    game.board[0][0] = game.board[0][1]
    game.board[0][2] = game.board[0][1]
    if game._board_has_no_start_matches():
        push_error("A board with an immediate horizontal match must fail the quality check.")
        quit(1)
        return
    if game._combo_score_multiplier(1) != 1 or game._combo_score_multiplier(5) != 5 or game._combo_score_multiplier(99) != 10 or game._combo_score_multiplier(0) != 1:
        push_error("Cascade score multiplier must clamp chain depth to a safe 1–10 range.")
        quit(1)
        return
    if game._match_clear_delay(Vector2i(4, 4), Vector2i(4, 4)) != 0.0 or not is_equal_approx(game._match_clear_delay(Vector2i(5, 4), Vector2i(4, 4)), 0.012) or not is_equal_approx(game._match_clear_delay(Vector2i(8, 8), Vector2i(0, 0)), 0.072):
        push_error("Match clear ripple must start at the origin and clamp distant tile delays.")
        quit(1)
        return
    if game._level_move_budget(1) != 30 or game._level_move_budget(100) != 29 or game._level_move_budget(1000) != 20 or game._level_move_budget(-5) != 30:
        push_error("Level move budget must scale gradually and respect its minimum.")
        quit(1)
        return
    if game._level_star_rating(12) != 3 or game._level_star_rating(5) != 2 or game._level_star_rating(4) != 1 or game._level_star_rating(-2) != 1:
        push_error("Level star rating must follow the 3/2/1-star move thresholds.")
        quit(1)
        return
    if game._boss_victory_gem_reward(5, 2) != 1 or game._boss_victory_gem_reward(10, 1) != 0 or game._boss_victory_gem_reward(4, 3) != 0:
        push_error("Boss milestone Gem rewards must require a boss level and at least two stars.")
        quit(1)
        return
    if game._booster_inventory_text(3) != "3 AVAILABLE" or game._booster_inventory_text(-1) != "0 AVAILABLE" or game._booster_inventory_text(10000) != "9999 AVAILABLE":
        push_error("Booster inventory display must clamp invalid counts.")
        quit(1)
        return
    if game._chapter_progress_text(1) != "LEVEL 1 / 100 • CHAPTER 1" or game._chapter_progress_text(101) != "LEVEL 101 / 200 • CHAPTER 2" or not game._chapter_progress_text(5001).contains("LEVEL 5000 / 5000"):
        push_error("Chapter progress labels must handle the normal and expanded level frontier.")
        quit(1)
        return
    if game._retry_hint_tier(0) != 0 or game._retry_hint_tier(10) != 1 or game._retry_hint_tier(15) != 2 or game._retry_hint_tier(-1) != 0:
        push_error("Retry assistance must progress through three bounded hint tiers.")
        quit(1)
        return
    game.unlocked_level = 1
    if game._safe_progress_frontier(0) != 1 or game._safe_progress_frontier(9000) != 1000:
        push_error("Progress frontier must clamp to the currently unlocked global cap.")
        quit(1)
        return
    game.unlocked_level = 800
    if game._safe_progress_frontier(9000) != 2000:
        push_error("Progress frontier must follow the 2,000-level expansion.")
        quit(1)
        return
    game.unlocked_level = 1500
    if game._safe_progress_frontier(9000) != 5000:
        push_error("Progress frontier must follow the 5,000-level expansion.")
        quit(1)
        return
    if game._objective_completion_text(0, 20) != "OBJECTIVE 0% • 0 / 20" or game._objective_completion_text(10, 20) != "OBJECTIVE 50% • 10 / 20" or not game._objective_completion_text(25, 20).contains("OBJECTIVE COMPLETE"):
        push_error("Objective completion text must show bounded percentage and completed state.")
        quit(1)
        return
    if game._score_coin_bonus(0) != 0 or game._score_coin_bonus(999) != 9 or game._score_coin_bonus(-500) != 0 or game._score_coin_bonus(3000000000) != 20000000:
        push_error("Score-based coin bonus must remain nonnegative and safely bounded.")
        quit(1)
        return
    var reward_preview: Dictionary = game._level_reward_preview(5, 3, 999)
    if reward_preview["coins"] != 119 or reward_preview["stars"] != 3 or reward_preview["gems"] != 1:
        push_error("Three-star boss reward preview must match the live award policy.")
        quit(1)
        return
    var standard_reward_preview: Dictionary = game._level_reward_preview(1, 2, 500)
    if standard_reward_preview["coins"] != 95 or standard_reward_preview["stars"] != 2 or standard_reward_preview["gems"] != 0:
        push_error("Standard level reward preview must calculate bounded score coins and rating rewards.")
        quit(1)
        return
    if not game._level_is_selectable(1, 1) or game._level_is_selectable(2, 1) or game._level_is_selectable(5001, 5000) or game._level_is_selectable(0, 10):
        push_error("Level selection must reject locked, out-of-cap and invalid levels.")
        quit(1)
        return
    if game._next_level_after_victory(1, 1) != 2:
        push_error("Next-level progression must advance the current frontier.")
        quit(1)
        return
    game.unlocked_level = 1000
    if game._next_level_after_victory(1000, 1000) != 1001:
        push_error("Level 1,000 progression must advance within the expanded cap.")
        quit(1)
        return
    game.unlocked_level = 2000
    if game._next_level_after_victory(2000, 2000) != 2001:
        push_error("Level 2,000 progression must advance within the 5,000 cap.")
        quit(1)
        return
    game.unlocked_level = 1
    if game._level_map_state_text(1, 1) != "CURRENT" or game._level_map_state_text(1, 2) != "CLEARED" or game._level_map_state_text(2, 1) != "LOCKED":
        push_error("Level map state labels must agree with unlock frontier.")
        quit(1)
        return
    game.unlocked_level = 1
    if game._map_page_bounds(0) != Vector2i(1, 21) or game._map_page_bounds(1) != game._map_page_bounds(0):
        push_error("Map pages must show unlocked levels plus the 20-level preview frontier.")
        quit(1)
        return
    game.unlocked_level = 800
    if game._level_cap() != 2000 or game._map_page_bounds(0) != Vector2i(1, 100) or game._map_page_bounds(8) != Vector2i(801, 820):
        push_error("Map preview bounds must expose the progression frontier safely after the 800-level cap expansion.")
        quit(1)
        return
    game.unlocked_level = 1500
    if game._level_cap() != 5000 or game._map_page_bounds(14) != Vector2i(1401, 1500):
        push_error("Map preview bounds must remain safe after the 1,500-level cap expansion.")
        quit(1)
        return
    # Representative level-generation sweep across every progression band.
    # Every sampled board must be 9x9, start without a free match, and retain
    # at least one legal swap, including boss and cap-expansion milestones.
    for sampled_level in [1, 2, 9, 10, 11, 20, 50, 100, 101, 250, 500, 799, 800, 801, 999, 1000, 1001, 1499, 1500, 1501, 1999, 2000, 2001, 2500, 3000, 4000, 4999, 5000]:
        game.level = sampled_level
        game._create_board()
        if game.board.size() != BOARD_SIZE or not game._board_has_no_start_matches() or not game._board_has_valid_move():
            push_error("Generated level %d must be a clean, playable 9x9 board." % sampled_level)
            quit(1)
            return

    # Daily reward policy: one claim per day, streak continuation only on
    # consecutive dates, streak reset after a missed day, and no clock rollback.
    game.daily_streak = 6
    game.last_daily_day = 200
    var same_day_status: Dictionary = game._daily_reward_status(200)
    var next_day_status: Dictionary = game._daily_reward_status(201)
    var missed_day_status: Dictionary = game._daily_reward_status(202)
    var rollback_status: Dictionary = game._daily_reward_status(199)
    if same_day_status["claimable"] or same_day_status["reason"] != "claimed":
        push_error("Daily reward must not be claimable twice on the same day.")
        quit(1)
        return
    if not next_day_status["claimable"] or next_day_status["streak"] != 7 or next_day_status["rewards"]["gems"] != 1:
        push_error("A consecutive seventh-day login must preview the bonus Gem.")
        quit(1)
        return
    if not missed_day_status["claimable"] or missed_day_status["streak"] != 1 or missed_day_status["rewards"]["gems"] != 0:
        push_error("Missing a calendar day must reset the next daily streak to day one.")
        quit(1)
        return
    if rollback_status["claimable"] or rollback_status["reason"] != "claimed":
        push_error("Moving the device clock backwards must not reopen a daily reward.")
        quit(1)
        return
    # Ambient and festival soundtrack profiles stay distinct and softly mixed.
    if game._event_music_theme_for_date(12, 24) != "christmas" or game._event_music_theme_for_date(10, 25) != "halloween" or game._event_music_theme_for_date(3, 10) != "holi" or game._event_music_theme_for_date(11, 2) != "diwali" or game._event_music_theme_for_date(11, 12) != "chhath" or game._event_music_theme_for_date(2, 8) != "lunar_new_year" or game._event_music_theme_for_date(6, 10) != "meadow":
        push_error("Seasonal music theme selection must cover each festival window and return to the calm meadow theme.")
        quit(1)
        return
    var meadow_music: Dictionary = game._music_profile_for_theme("meadow")
    var christmas_music: Dictionary = game._music_profile_for_theme("christmas")
    var holi_music: Dictionary = game._music_profile_for_theme("holi")
    if meadow_music["pitch"] == christmas_music["pitch"] or meadow_music["pitch"] == holi_music["pitch"] or meadow_music["volume"] > -18.0:
        push_error("Seasonal music profiles must be distinct and the default ambient mix must stay gentle.")
        quit(1)
        return

    if game._daily_reward_coins_for_streak(1) != 125 or game._daily_reward_coins_for_streak(36500) != 912600:
        push_error("Daily coin rewards must scale predictably and clamp the streak.")
        quit(1)
        return

    # Wallet credits report only the amount actually added and never overflow
    # the bounded local currency balances.
    game.coins = 1999999990
    game.stars = 1999999999
    game.gems = 2000000000
    var capped_wallet: Dictionary = game._add_wallet_rewards(100, 50, 10)
    if capped_wallet["coins"] != 10 or capped_wallet["stars"] != 1 or capped_wallet["gems"] != 0:
        push_error("Wallet reward credit must report the exact amount accepted at the currency cap.")
        quit(1)
        return
    var negative_wallet: Dictionary = game._add_wallet_rewards(-500, -10, -1)
    if negative_wallet["coins"] != 0 or negative_wallet["stars"] != 0 or negative_wallet["gems"] != 0:
        push_error("Negative reward inputs must never remove or add wallet currency.")
        quit(1)
        return

    # Seeded board-generation stress sweep: exercise obstacle and boss
    # layouts repeatedly so a lucky single random board cannot hide dead starts.
    # 24 deterministic seeds × 12 progression milestones = 288 board checks.
    var stress_levels: Array[int] = [1, 10, 20, 50, 100, 250, 500, 800, 1000, 1500, 2000, 5000]
    for stress_seed in range(24):
        seed(73000 + stress_seed)
        for stress_level in stress_levels:
            game.level = stress_level
            game._create_board()
            var blocker_total := 0
            var board_shape_valid: bool = game.board.size() == BOARD_SIZE
            for stress_row in game.board:
                if stress_row.size() != BOARD_SIZE:
                    board_shape_valid = false
                for stress_piece in stress_row:
                    if stress_piece == -2:
                        blocker_total += 1
                    elif stress_piece < 0 or stress_piece > 5:
                        board_shape_valid = false
            var specials_valid: bool = true
            for special_position in game.specials:
                if special_position.x < 0 or special_position.x >= BOARD_SIZE or special_position.y < 0 or special_position.y >= BOARD_SIZE:
                    specials_valid = false
                elif game.board[special_position.y][special_position.x] < 0:
                    specials_valid = false
            if not board_shape_valid or not specials_valid or not game._board_has_no_start_matches() or not game._board_has_valid_move() or blocker_total > 12:
                push_error("Seed %d generated an invalid, malformed or dead 9x9 board at level %d." % [stress_seed, stress_level])
                quit(1)
                return

    game.unlocked_level = 1
    game.free()
    print("Sugar Spark gameplay logic smoke tests passed.")
    quit(0)
