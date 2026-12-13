extends Control

const SIZE := 10
const TYPES := ["◆", "●", "✦", "♦", "★"]
const COLORS := [
    Color("#55D6FF"),
    Color("#FF78B7"),
    Color("#FFE16A"),
    Color("#A78BFA"),
    Color("#72E6A0")
]

var board: Array = []
var cells: Array = []
var selected := Vector2i(-1, -1)
var score := 0
var moves := 30
var collected := 0
var target := 30

var score_label: Label
var moves_label: Label
var goal_label: Label
var message_label: Label
var grid: GridContainer

func _ready() -> void:
    randomize()
    _build_game()

func _build_game() -> void:
    var bg = ColorRect.new()
    bg.color = Color("#170D35")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var layout = VBoxContainer.new()
    layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layout.add_theme_constant_override("separation", 12)
    layout.add_theme_constant_override("margin_left", 16)
    layout.add_theme_constant_override("margin_right", 16)
    layout.add_theme_constant_override("margin_top", 24)
    layout.add_theme_constant_override("margin_bottom", 18)
    add_child(layout)

    var title = Label.new()
    title.text = "✨ SUGAR SPARK 2.0 ✨"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 30)
    title.add_theme_color_override("font_color", Color("#FFD86B"))
    layout.add_child(title)

    var subtitle = Label.new()
    subtitle.text = "MAGICAL MATCH-3 ADVENTURE"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 15)
    subtitle.add_theme_color_override("font_color", Color("#D9C8FF"))
    layout.add_child(subtitle)

    var hud = HBoxContainer.new()
    hud.alignment = BoxContainer.ALIGNMENT_CENTER
    layout.add_child(hud)

    score_label = _make_label("SCORE: 0")
    moves_label = _make_label("MOVES: 30")
    hud.add_child(score_label)
    hud.add_child(moves_label)

    goal_label = _make_label("COLLECT: 0 / 30")
    goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    layout.add_child(goal_label)

    var spacer = Control.new()
    spacer.custom_minimum_size.y = 8
    layout.add_child(spacer)

    grid = GridContainer.new()
    grid.columns = SIZE
    grid.add_theme_constant_override("h_separation", 3)
    grid.add_theme_constant_override("v_separation", 3)
    grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    layout.add_child(grid)

    _create_board()

    message_label = _make_label("Welcome, Champion! Select two nearby Sugar pieces.")
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    layout.add_child(message_label)

    var sparky = Label.new()
    sparky.text = "⭐ SPARKY: Let's make some magic!"
    sparky.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    sparky.add_theme_font_size_override("font_size", 19)
    sparky.add_theme_color_override("font_color", Color("#FFD86B"))
    layout.add_child(sparky)

    var help_button = Button.new()
    help_button.text = "❔ HELP"
    help_button.custom_minimum_size.y = 48
    help_button.pressed.connect(_show_help)
    layout.add_child(help_button)

    var restart_button = Button.new()
    restart_button.text = "↻ RESTART LEVEL"
    restart_button.custom_minimum_size.y = 48
    restart_button.pressed.connect(_restart)
    layout.add_child(restart_button)

func _make_label(value: String) -> Label:
    var label = Label.new()
    label.text = value
    label.add_theme_font_size_override("font_size", 17)
    label.add_theme_color_override("font_color", Color.WHITE)
    return label

func _create_board() -> void:
    board.clear()
    cells.clear()

    for y in range(SIZE):
        var row: Array = []
        var button_row: Array = []

        for x in range(SIZE):
            var piece = randi_range(0, TYPES.size() - 1)
            row.append(piece)

            var cell = Button.new()
            cell.custom_minimum_size = Vector2(57, 57)
            cell.add_theme_font_size_override("font_size", 25)
            cell.pressed.connect(_on_cell_pressed.bind(x, y))
            grid.add_child(cell)
            button_row.append(cell)

        board.append(row)
        cells.append(button_row)

    _refresh_board()

func _refresh_board() -> void:
    for y in range(SIZE):
        for x in range(SIZE):
            var piece: int = board[y][x]
            var cell: Button = cells[y][x]
            cell.text = TYPES[piece]
            cell.add_theme_color_override("font_color", COLORS[piece])
            cell.add_theme_color_override("font_hover_color", Color.WHITE)
            cell.add_theme_stylebox_override("normal", _cell_style())
            cell.add_theme_stylebox_override("hover", _cell_style())
            cell.add_theme_stylebox_override("pressed", _cell_style())
            if selected == Vector2i(x, y):
                cell.modulate = Color("#FFE16A")
            else:
                cell.modulate = Color.WHITE

    score_label.text = "SCORE: %d" % score
    moves_label.text = "MOVES: %d" % moves
    goal_label.text = "COLLECT: %d / %d" % [collected, target]

func _cell_style() -> StyleBoxFlat:
    var style = StyleBoxFlat.new()
    style.bg_color = Color("#34245B")
    style.set_corner_radius_all(7)
    style.set_border_width_all(1)
    style.border_color = Color("#765CA8")
    return style

func _on_cell_pressed(x: int, y: int) -> void:
    if moves <= 0 or collected >= target:
        return

    var current = Vector2i(x, y)

    if selected.x == -1:
        selected = current
        _refresh_board()
        return

    if selected == current:
        selected = Vector2i(-1, -1)
        _refresh_board()
        return

    if abs(selected.x - x) + abs(selected.y - y) != 1:
        selected = current
        _refresh_board()
        return

    var previous = selected
    selected = Vector2i(-1, -1)
    _swap(previous, current)

    var matches = _find_matches()
    if matches.is_empty():
        _swap(previous, current)
        message_label.text = "No match! Try another move."
        _refresh_board()
        return

    moves -= 1
    _resolve_matches()
    _check_game_state()

func _swap(a: Vector2i, b: Vector2i) -> void:
    var temp = board[a.y][a.x]
    board[a.y][a.x] = board[b.y][b.x]
    board[b.y][b.x] = temp

func _find_matches() -> Dictionary:
    var found := {}

    for y in range(SIZE):
        var start = 0
        while start < SIZE:
            var finish = start + 1
            while finish < SIZE and board[y][finish] == board[y][start]:
                finish += 1
            if finish - start >= 3:
                for x in range(start, finish):
                    found[Vector2i(x, y)] = true
            start = finish

    for x in range(SIZE):
        var start = 0
        while start < SIZE:
            var finish = start + 1
            while finish < SIZE and board[finish][x] == board[start][x]:
                finish += 1
            if finish - start >= 3:
                for y in range(start, finish):
                    found[Vector2i(x, y)] = true
            start = finish

    return found

func _resolve_matches() -> void:
    var chain := 0

    while true:
        var matches = _find_matches()
        if matches.is_empty():
            break

        chain += 1
        var count = matches.size()
        score += count * 10 * chain
        collected += count

        for point in matches:
            board[point.y][point.x] = -1

        for x in range(SIZE):
            var remaining: Array = []
            for y in range(SIZE - 1, -1, -1):
                if board[y][x] != -1:
                    remaining.append(board[y][x])

            var index = 0
            for y in range(SIZE - 1, -1, -1):
                if index < remaining.size():
                    board[y][x] = remaining[index]
                    index += 1
                else:
                    board[y][x] = randi_range(0, TYPES.size() - 1)

    if chain > 1:
        message_label.text = "Amazing! %d COMBOS! Sparky is cheering!" % chain
    else:
        message_label.text = "Sweet move! Keep going, Champion!"

    _refresh_board()

func _check_game_state() -> void:
    if collected >= target:
        message_label.text = "🏆 LEVEL COMPLETE! You're a Sugar Champion!"
    elif moves <= 0:
        message_label.text = "Level over! Press Restart and try again."
    _refresh_board()

func _show_help() -> void:
    message_label.text = "Swap nearby pieces. Match 3 or more same shapes. Collect 30 Sugar pieces in 30 moves!"

func _restart() -> void:
    score = 0
    moves = 30
    collected = 0
    selected = Vector2i(-1, -1)

    for child in grid.get_children():
        child.queue_free()

    _create_board()
    message_label.text = "New level! Let's make some magic!"
    _refresh_board()
