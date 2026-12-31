extends Control

const SIZE := 9
const MAP_PAGE_SIZE := 100
const TYPES := ["◆", "●", "✦", "♦", "★", "⬟"]
const TYPE_NAMES := ["AZURE", "ROSE", "AMBER", "VIOLET", "MINT", "CORAL"]
const COLORS := [
    Color("#55D6FF"), Color("#FF78B7"), Color("#FFE16A"),
    Color("#A78BFA"), Color("#72E6A0"), Color("#FF986B")
]
var FONT_HEADING: Font
var FONT_BODY: Font
const BACKGROUND_TEXTURE = preload("res://game/assets/sugar_valley_bg.svg")
const SUGAR_TEXTURES := [
    preload("res://game/assets/sugar_azure.svg"),
    preload("res://game/assets/sugar_rose.svg"),
    preload("res://game/assets/sugar_amber.svg"),
    preload("res://game/assets/sugar_violet.svg"),
    preload("res://game/assets/sugar_mint.svg"),
    preload("res://game/assets/sugar_coral.svg")
]
const SAVE_PATH := "user://sugar_spark_progress.cfg"
const SFX_SWAP := preload("res://game/assets/audio/tile-swap.ogg")
const SFX_MATCH := preload("res://game/assets/audio/tile-match.ogg")
const SPARKY_TEXTURE := preload("res://game/assets/sparky.webp")
const BACKGROUND_MUSIC := preload("res://game/assets/audio/background-music.ogg")
const OUTFIT_NAMES := ["Classic Star", "Azure Hero", "Rose Radiance", "Amber Adventurer", "Violet Voyager", "Mint Guardian", "Coral Comet", "Crystal Knight", "Golden Champion", "Starlight Suit", "Festival Spark", "Legendary Glow"]
const ACCESSORY_NAMES := ["Star Badge", "Spark Crown", "Moon Clip", "Crystal Goggles", "Hero Cape", "Comet Scarf", "Cloud Headband", "Golden Wings", "Rainbow Pin", "Starlight Halo", "Explorer Hat", "Royal Crown", "Lightning Brooch", "Gem Pendant", "Festival Garland", "Aurora Mask", "Champion Medal", "Sugar Wand", "Phoenix Feather", "Magic Circlet"]
const OUTFIT_COLORS := [Color("#3B82F6"), Color("#38BDF8"), Color("#F472B6"), Color("#F59E0B"), Color("#8B5CF6"), Color("#34D399"), Color("#FB7185"), Color("#64748B"), Color("#EAB308"), Color("#A78BFA"), Color("#14B8A6"), Color("#FDE68A")]

var board: Array = []
var cells: Array = []
var specials: Dictionary = {}
var selected := Vector2i(-1, -1)
var last_swap_to := Vector2i(-1, -1)
var score := 0
var moves := 30
var collected := 0
var target := 30
var target_type := -1
var level := 1
var unlocked_level := 1
var map_page := 0
var coins := 0
var gems := 0
var stars := 0
var last_level_rewards := {"coins": 0, "stars": 0, "gems": 0}
var failed_attempts := 0
var daily_streak := 0
var last_daily_day := -1
var booster_counts := {"shuffle": 3, "hammer": 2, "rainbow": 0, "nova": 0}
var rainbow_unlocked := false
var nova_unlocked := false
var owned_outfits := 1
var owned_accessories := 1
var equipped_outfit := 0
var equipped_accessory := 0
var music_enabled := true
var sfx_enabled := true
var music_player: AudioStreamPlayer
var music_theme_tween: Tween
var music_mode := "ambient"
var active_event_music := "meadow"
var game_active := false
var resolving_turn := false
var session_available := false
var application_pause_pending := false
var swipe_tracking := false
var swipe_start_position := Vector2.ZERO
var swipe_start_cell := Vector2i(-1, -1)

var score_label: Label
var moves_label: Label
var goal_label: Label
var objective_progress: ProgressBar
var message_label: Label
var active_sparky_art: TextureRect
var sparky_reaction_tween: Tween
var grid: GridContainer
var board_panel: PanelContainer
var root_layout: VBoxContainer
var shared_cell_style: StyleBoxFlat
var gem_idle_timer: Timer
var gem_idle_row := 0

func _input(event: InputEvent) -> void:
    if not game_active or resolving_turn:
        return
    if event is InputEventScreenTouch:
        var touch := event as InputEventScreenTouch
        if touch.pressed:
            swipe_start_cell = _board_cell_at_position(touch.position)
            swipe_start_position = touch.position
            swipe_tracking = swipe_start_cell.x >= 0
        elif swipe_tracking:
            var origin := swipe_start_cell
            var destination := _touch_swipe_target(origin, touch.position - swipe_start_position, touch.canceled)
            swipe_tracking = false
            swipe_start_cell = Vector2i(-1, -1)
            if destination.x >= 0 and _is_valid_sugar_cell(origin):
                get_viewport().set_input_as_handled()
                # A drag is one intentional swap: select its origin directly so
                # an earlier tap selection cannot trigger an unintended extra move.
                selected = origin
                _refresh_board()
                _on_cell_pressed(destination.x, destination.y)

func _touch_swipe_target(start: Vector2i, delta: Vector2, canceled: bool = false) -> Vector2i:
    # Android can cancel a touch when a system gesture or app interruption takes over.
    # A cancelled gesture must never be interpreted as an intentional board move.
    if canceled:
        return Vector2i(-1, -1)
    return _swipe_target_cell(start, delta)

func _board_cell_at_position(position: Vector2) -> Vector2i:
    if cells.size() != SIZE:
        return Vector2i(-1, -1)
    for y in range(SIZE):
        if cells[y].size() != SIZE:
            continue
        for x in range(SIZE):
            var cell: Button = cells[y][x]
            if is_instance_valid(cell) and cell.get_global_rect().has_point(position):
                return Vector2i(x, y)
    return Vector2i(-1, -1)

func _swipe_target_cell(start: Vector2i, delta: Vector2, threshold: float = 24.0) -> Vector2i:
    if start.x < 0 or start.x >= SIZE or start.y < 0 or start.y >= SIZE:
        return Vector2i(-1, -1)
    if delta.length() < threshold:
        return Vector2i(-1, -1)
    var direction := Vector2i.ZERO
    if absf(delta.x) >= absf(delta.y):
        direction.x = 1 if delta.x > 0.0 else -1
    else:
        direction.y = 1 if delta.y > 0.0 else -1
    var target_cell := start + direction
    if target_cell.x < 0 or target_cell.x >= SIZE or target_cell.y < 0 or target_cell.y >= SIZE:
        return Vector2i(-1, -1)
    return target_cell

func _notification(what: int) -> void:
    # Android hardware Back should navigate within the game instead of
    # closing the app and losing the player's current board.
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        get_tree().set_quit_on_go_back(false)
        if game_active:
            _pause_game()
        else:
            _show_home()
    elif what == NOTIFICATION_APPLICATION_PAUSED:
        # Save and freeze gameplay while Android backgrounds the app. Avoid
        # rebuilding controls during the OS pause notification itself.
        _handle_application_pause()
    elif what == NOTIFICATION_APPLICATION_RESUMED and _consume_application_pause():
        # Rebuild the pause screen after Android has resumed rendering.
        _show_pause()

func _handle_application_pause() -> void:
    if not game_active:
        return
    _pause_game_state()
    session_available = true
    _save_progress()
    application_pause_pending = true

func _consume_application_pause() -> bool:
    if not application_pause_pending:
        return false
    application_pause_pending = false
    return true

func _ready() -> void:
    FONT_HEADING = load("res://game/assets/fonts/Baloo2.ttf") as Font
    FONT_BODY = load("res://game/assets/fonts/Nunito.ttf") as Font
    shared_cell_style = _cell_style()
    gem_idle_timer = Timer.new()
    gem_idle_timer.wait_time = 0.82
    gem_idle_timer.timeout.connect(_animate_gem_idle_wave)
    add_child(gem_idle_timer)
    gem_idle_timer.start()
    get_tree().set_quit_on_go_back(false)
    randomize()
    _load_progress()
    music_player = AudioStreamPlayer.new()
    var music_stream := BACKGROUND_MUSIC as AudioStreamOggVorbis
    music_stream.loop = true
    music_player.stream = music_stream
    music_player.volume_db = -19.0
    add_child(music_player)
    if music_enabled:
        music_player.play()
    _apply_event_music_theme()
    _show_home()

func _load_progress() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) == OK:
        unlocked_level = int(cfg.get_value("progress", "unlocked_level", 1))
        level = int(cfg.get_value("progress", "level", 1))
        coins = int(cfg.get_value("wallet", "coins", 0))
        gems = int(cfg.get_value("wallet", "gems", 0))
        stars = int(cfg.get_value("wallet", "stars", 0))
        failed_attempts = int(cfg.get_value("progress", "failed_attempts", 0))
        daily_streak = int(cfg.get_value("daily", "streak", 0))
        last_daily_day = int(cfg.get_value("daily", "last_day", -1))
        booster_counts["shuffle"] = int(cfg.get_value("boosters", "shuffle", 3))
        booster_counts["hammer"] = int(cfg.get_value("boosters", "hammer", 2))
        booster_counts["rainbow"] = int(cfg.get_value("boosters", "rainbow", 1))
        booster_counts["nova"] = int(cfg.get_value("boosters", "nova", 0))
        rainbow_unlocked = bool(cfg.get_value("boosters", "rainbow_unlocked", false))
        nova_unlocked = bool(cfg.get_value("boosters", "nova_unlocked", false))
        owned_outfits = int(cfg.get_value("wardrobe", "owned_outfits", 1))
        owned_accessories = int(cfg.get_value("wardrobe", "owned_accessories", 1))
        equipped_outfit = int(cfg.get_value("wardrobe", "equipped_outfit", 0))
        equipped_accessory = int(cfg.get_value("wardrobe", "equipped_accessory", 0))
        music_enabled = bool(cfg.get_value("audio", "music_enabled", true))
        sfx_enabled = bool(cfg.get_value("audio", "sfx_enabled", true))
    owned_outfits = maxi(1, owned_outfits)
    owned_accessories = maxi(1, owned_accessories)
    equipped_outfit = clampi(equipped_outfit, 0, OUTFIT_NAMES.size() - 1)
    equipped_accessory = clampi(equipped_accessory, 0, ACCESSORY_NAMES.size() - 1)
    if (owned_outfits & (1 << equipped_outfit)) == 0:
        equipped_outfit = 0
    if (owned_accessories & (1 << equipped_accessory)) == 0:
        equipped_accessory = 0
    _sanitize_progress()
    _load_saved_session(cfg)

func _load_saved_session(cfg: ConfigFile) -> void:
    session_available = false
    if not bool(cfg.get_value("session", "available", false)):
        return
    var saved_board: Variant = cfg.get_value("session", "board", [])
    if not (saved_board is Array) or saved_board.size() != SIZE:
        return
    var restored_board: Array = []
    for row_value in saved_board:
        if not (row_value is Array) or row_value.size() != SIZE:
            return
        var restored_row: Array = []
        for piece_value in row_value:
            if typeof(piece_value) != TYPE_INT:
                return
            var piece: int = piece_value
            if piece < -2 or piece >= TYPES.size():
                return
            restored_row.append(piece)
        restored_board.append(restored_row)
    var restored_specials: Dictionary = {}
    var saved_specials: Variant = cfg.get_value("session", "specials", [])
    if not (saved_specials is Array):
        return
    var allowed_specials := ["striped", "wrapped", "rainbow", "fire", "lightning", "crystal_bomb", "magic_star"]
    for entry in saved_specials:
        if not (entry is Dictionary):
            return
        var x_value: Variant = entry.get("x", -1)
        var y_value: Variant = entry.get("y", -1)
        var kind_value: Variant = entry.get("kind", "")
        if typeof(x_value) != TYPE_INT or typeof(y_value) != TYPE_INT or typeof(kind_value) != TYPE_STRING:
            return
        var x: int = x_value
        var y: int = y_value
        var kind: String = kind_value
        var special_position := Vector2i(x, y)
        if x < 0 or x >= SIZE or y < 0 or y >= SIZE or not allowed_specials.has(kind):
            return
        if restored_board[y][x] < 0 or restored_specials.has(special_position):
            return
        restored_specials[special_position] = kind
    var saved_level := int(cfg.get_value("session", "level", -1))
    var saved_moves := int(cfg.get_value("session", "moves", -1))
    var saved_target := int(cfg.get_value("session", "target", -1))
    var saved_collected := int(cfg.get_value("session", "collected", -1))
    var saved_score := int(cfg.get_value("session", "score", 0))
    var saved_target_type := int(cfg.get_value("session", "target_type", -1))
    if saved_level < 1 or saved_level > unlocked_level or saved_moves < 1 or saved_moves > 100 or saved_target < 1 or saved_target > 1000 or saved_collected < 0 or saved_collected > saved_target or saved_score < 0 or saved_target_type < -1 or saved_target_type >= TYPES.size():
        return
    board = restored_board
    specials = restored_specials
    level = saved_level
    score = saved_score
    moves = saved_moves
    target = saved_target
    collected = saved_collected
    target_type = saved_target_type
    selected = Vector2i(-1, -1)
    last_swap_to = Vector2i(-1, -1)
    session_available = true

func _sanitize_progress() -> void:
    # Keep local save data within the game's supported progression and wallet ranges.
    unlocked_level = clampi(unlocked_level, 1, 5000)
    level = clampi(level, 1, unlocked_level)
    # Bound persisted balances and inventories so damaged local saves cannot
    # overflow UI counters or create effectively unlimited booster stock.
    coins = clampi(coins, 0, 2000000000)
    gems = clampi(gems, 0, 2000000000)
    stars = clampi(stars, 0, 2000000000)
    failed_attempts = clampi(failed_attempts, 0, 1000000)
    daily_streak = clampi(daily_streak, 0, 36500)
    last_daily_day = maxi(-1, last_daily_day)
    for booster_name in booster_counts:
        booster_counts[booster_name] = clampi(int(booster_counts[booster_name]), 0, 9999)
    owned_outfits = maxi(1, owned_outfits) & ((1 << OUTFIT_NAMES.size()) - 1)
    owned_accessories = maxi(1, owned_accessories) & ((1 << ACCESSORY_NAMES.size()) - 1)
    equipped_outfit = clampi(equipped_outfit, 0, OUTFIT_NAMES.size() - 1)
    equipped_accessory = clampi(equipped_accessory, 0, ACCESSORY_NAMES.size() - 1)
    if (owned_outfits & (1 << equipped_outfit)) == 0:
        equipped_outfit = 0
    if (owned_accessories & (1 << equipped_accessory)) == 0:
        equipped_accessory = 0

func _add_wallet_rewards(coin_reward: int, star_reward: int, gem_reward: int) -> Dictionary:
    # Apply rewards through one bounded path and report the amount actually credited.
    var old_coins := coins
    var old_stars := stars
    var old_gems := gems
    var safe_coin_reward := clampi(coin_reward, 0, 2000000000)
    var safe_star_reward := clampi(star_reward, 0, 2000000000)
    var safe_gem_reward := clampi(gem_reward, 0, 2000000000)
    coins = mini(2000000000, coins + safe_coin_reward)
    stars = mini(2000000000, stars + safe_star_reward)
    gems = mini(2000000000, gems + safe_gem_reward)
    return {"coins": coins - old_coins, "stars": stars - old_stars, "gems": gems - old_gems}


func _session_save_status() -> Dictionary:
    var valid_board := board.size() == SIZE
    if valid_board:
        for row_value in board:
            if not (row_value is Array) or row_value.size() != SIZE:
                valid_board = false
                break
            for piece_value in row_value:
                if typeof(piece_value) != TYPE_INT or int(piece_value) < -2 or int(piece_value) >= TYPES.size():
                    valid_board = false
                    break
            if not valid_board:
                break
    var valid_specials := true
    var allowed_specials := ["striped", "wrapped", "rainbow", "fire", "lightning", "crystal_bomb", "magic_star"]
    for cell in specials:
        var position: Vector2i = cell
        var kind := str(specials[cell])
        if position.x < 0 or position.x >= SIZE or position.y < 0 or position.y >= SIZE or not allowed_specials.has(kind):
            valid_specials = false
            break
        if not valid_board or board[position.y][position.x] < 0:
            valid_specials = false
            break
    var valid_state := valid_board and valid_specials and level >= 1 and level <= unlocked_level and moves >= 1 and moves <= 100 and target >= 1 and target <= 1000 and collected >= 0 and collected <= target and score >= 0 and target_type >= -1 and target_type < TYPES.size()
    return {"available": valid_state and (game_active or session_available), "valid": valid_state}

func _can_resume_saved_game() -> bool:
    if not session_available:
        return false
    var status: Dictionary = _session_save_status()
    return bool(status.get("available", false)) and bool(status.get("valid", false))

func _save_progress() -> bool:
    var cfg := ConfigFile.new()
    cfg.set_value("progress", "unlocked_level", unlocked_level)
    cfg.set_value("progress", "level", level)
    cfg.set_value("progress", "failed_attempts", failed_attempts)
    cfg.set_value("daily", "streak", daily_streak)
    cfg.set_value("daily", "last_day", last_daily_day)
    cfg.set_value("wallet", "coins", coins)
    cfg.set_value("wallet", "gems", gems)
    cfg.set_value("wallet", "stars", stars)
    for booster_name in booster_counts:
        cfg.set_value("boosters", booster_name, booster_counts[booster_name])
    cfg.set_value("boosters", "rainbow_unlocked", rainbow_unlocked)
    cfg.set_value("boosters", "nova_unlocked", nova_unlocked)
    cfg.set_value("wardrobe", "owned_outfits", owned_outfits)
    cfg.set_value("wardrobe", "owned_accessories", owned_accessories)
    cfg.set_value("wardrobe", "equipped_outfit", equipped_outfit)
    cfg.set_value("wardrobe", "equipped_accessory", equipped_accessory)
    cfg.set_value("audio", "music_enabled", music_enabled)
    cfg.set_value("audio", "sfx_enabled", sfx_enabled)
    var session_status: Dictionary = _session_save_status()
    var keep_session := bool(session_status.get("available", false))
    cfg.set_value("session", "available", keep_session)
    if keep_session:
        cfg.set_value("session", "board", board.duplicate(true))
        cfg.set_value("session", "level", level)
        cfg.set_value("session", "score", score)
        cfg.set_value("session", "moves", moves)
        cfg.set_value("session", "collected", collected)
        cfg.set_value("session", "target", target)
        cfg.set_value("session", "target_type", target_type)
        var saved_specials: Array = []
        for cell in specials:
            var position: Vector2i = cell
            saved_specials.append({"x": position.x, "y": position.y, "kind": str(specials[cell])})
        cfg.set_value("session", "specials", saved_specials)
    var save_error: Error = cfg.save(SAVE_PATH)
    if save_error != OK:
        push_warning("Sugar Spark could not save player progress (error %d)." % save_error)
        return false
    return true

func _clear_screen() -> void:
    active_sparky_art = null
    for child in get_children():
        if child == music_player:
            continue
        child.queue_free()
    await get_tree().process_frame

func _make_background() -> void:
    var bg := TextureRect.new()
    bg.texture = BACKGROUND_TEXTURE
    bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    bg.stretch_mode = TextureRect.STRETCH_SCALE
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

func _make_label(value: String, size: int = 18, color: Color = Color.WHITE) -> Label:
    var label := Label.new()
    label.text = value
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    var selected_font: Font = FONT_HEADING if size >= 26 else FONT_BODY
    if selected_font != null:
        label.add_theme_font_override("font", selected_font)
    label.add_theme_font_size_override("font_size", size)
    label.add_theme_color_override("font_color", color)
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return label

func _make_button(value: String, callback: Callable, min_height: float = 52.0) -> Button:
    var button := Button.new()
    button.text = value
    button.tooltip_text = value.strip_edges()
    button.focus_mode = Control.FOCUS_ALL
    button.custom_minimum_size = Vector2(0, min_height)
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if FONT_HEADING != null:
        button.add_theme_font_override("font", FONT_HEADING)
    button.add_theme_font_size_override("font_size", 18)

    # Brighter, more playful jewel palette: menu actions get their own candy-
    # inspired colour families while keeping Sugar Spark's readable white text.
    var accent := Color("#62E8FF")
    var base_colour := Color("#286BAA")
    var label_text := value.to_upper()
    if label_text.contains("PLAY") or label_text.contains("RESUME"):
        accent = Color("#FFE66D")
        base_colour = Color("#A95C18")
    elif label_text.contains("MAP") or label_text.contains("EXPLORE"):
        accent = Color("#9AF4D0")
        base_colour = Color("#287C71")
    elif label_text.contains("REWARD") or label_text.contains("GIFT"):
        accent = Color("#FFB8EA")
        base_colour = Color("#9C438D")
    elif label_text.contains("SPARKY") or label_text.contains("WARDROBE"):
        accent = Color("#FFD28B")
        base_colour = Color("#7750A8")
    elif label_text.contains("HINT") or label_text.contains("BOOST"):
        accent = Color("#A9F4FF")
        base_colour = Color("#365EAA")

    var normal := StyleBoxFlat.new()
    normal.bg_color = base_colour
    normal.set_corner_radius_all(20)
    normal.set_border_width_all(2)
    normal.border_color = accent
    normal.shadow_color = Color("#10051FCC")
    normal.shadow_size = 7
    normal.shadow_offset = Vector2(0, 4)
    var hover := normal.duplicate()
    hover.bg_color = base_colour.lightened(0.18)
    hover.border_color = Color("#FFFFFF")
    hover.shadow_size = 10
    var pressed_style := normal.duplicate()
    pressed_style.bg_color = base_colour.darkened(0.22)
    pressed_style.shadow_size = 1
    pressed_style.shadow_offset = Vector2(0, 1)
    pressed_style.border_color = Color("#FFF6A8")
    var focus_style := normal.duplicate()
    focus_style.set_border_width_all(3)
    focus_style.border_color = Color("#FFF6A8")
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed_style)
    button.add_theme_stylebox_override("focus", focus_style)
    button.add_theme_color_override("font_color", Color("#FFF9FF"))
    button.add_theme_color_override("font_hover_color", Color("#FFF6A8"))
    button.add_theme_color_override("font_pressed_color", Color.WHITE)
    button.pressed.connect(callback)
    return button

func _event_music_theme_for_date(month: int, day: int) -> String:
    # Seasonal arrangements are selected automatically; dates use broad
    # festival windows so the soundtrack changes during the celebration.
    if month == 12 and day >= 15:
        return "christmas"
    if month == 10 and day >= 20 and day <= 31:
        return "halloween"
    if month == 3 and day >= 1 and day <= 20:
        return "holi"
    if (month == 10 and day >= 1 and day <= 15) or (month == 11 and day <= 5):
        return "diwali"
    if (month == 10 and day >= 15) or (month == 11 and day >= 5 and day <= 20):
        return "chhath"
    if (month == 1 and day >= 20) or (month == 2 and day <= 20):
        return "lunar_new_year"
    return "meadow"

func _music_profile_for_theme(theme: String) -> Dictionary:
    # Pitch and level variations create a gentle seasonal colour while keeping
    # the soundtrack soft enough for long mobile play sessions.
    match theme:
        "christmas": return {"pitch": 0.94, "volume": -21.0}
        "halloween": return {"pitch": 0.88, "volume": -22.0}
        "holi": return {"pitch": 1.08, "volume": -19.0}
        "diwali": return {"pitch": 1.04, "volume": -19.5}
        "chhath": return {"pitch": 0.97, "volume": -21.0}
        "lunar_new_year": return {"pitch": 1.12, "volume": -19.0}
        _: return {"pitch": 1.0, "volume": -20.0}

func _apply_event_music_theme() -> void:
    var date := Time.get_date_dict_from_system()
    active_event_music = _event_music_theme_for_date(int(date.get("month", 1)), int(date.get("day", 1)))
    _set_music_theme(active_event_music)

func _set_music_theme(theme: String) -> void:
    if not is_instance_valid(music_player):
        return
    var profile := _music_profile_for_theme(theme)
    music_mode = theme
    music_player.pitch_scale = float(profile["pitch"])
    music_player.volume_db = float(profile["volume"])

func _play_booster_music() -> void:
    if not music_enabled or not is_instance_valid(music_player):
        return
    if music_theme_tween != null and music_theme_tween.is_running():
        music_theme_tween.kill()
    music_mode = "booster"
    music_player.pitch_scale = 1.22
    music_player.volume_db = -16.5
    music_theme_tween = create_tween()
    music_theme_tween.tween_interval(2.8)
    music_theme_tween.tween_callback(func() -> void:
        _set_music_theme(active_event_music)
    )

func _play_magic_blast_sfx() -> void:
    # A short procedural crystal-boom: low descending thump plus a bright,
    # airy sparkle tail. Generated locally so no external audio asset is needed.
    if not sfx_enabled:
        return
    var stream := AudioStreamGenerator.new()
    stream.mix_rate = 22050.0
    stream.buffer_length = 0.55
    var player := AudioStreamPlayer.new()
    player.stream = stream
    player.volume_db = -5.0
    add_child(player)
    player.play()
    var playback := player.get_stream_playback() as AudioStreamGeneratorPlayback
    if playback == null:
        player.queue_free()
        return
    var sample_count := 11025
    var samples := PackedVector2Array()
    samples.resize(sample_count)
    for i in range(sample_count):
        var t := float(i) / 22050.0
        var decay := exp(-t * 7.5)
        var thump := sin(TAU * (92.0 - 48.0 * t) * t) * exp(-t * 11.0)
        var sparkle := sin(TAU * (720.0 + 900.0 * t) * t) * exp(-t * 5.0)
        var shimmer := sin(TAU * 1480.0 * t) * exp(-t * 8.0)
        var noise := sin(float(i * 17 + 31) * 12.9898) * exp(-t * 18.0)
        var sample := clampf(thump * 0.48 + sparkle * 0.19 + shimmer * 0.08 + noise * 0.12, -0.9, 0.9) * decay
        samples[i] = Vector2(sample, sample)
    playback.push_buffer(samples)
    player.finished.connect(player.queue_free)

func _play_magic_blast_visual(center: Vector2i) -> void:
    # Quick luminous pulse and restrained screen nudge; keep it readable on phones.
    if is_instance_valid(root_layout):
        var original := root_layout.position
        var shake := create_tween()
        shake.tween_property(root_layout, "position", original + Vector2(5, -3), 0.035)
        shake.tween_property(root_layout, "position", original + Vector2(-4, 2), 0.045)
        shake.tween_property(root_layout, "position", original + Vector2(2, -1), 0.04)
        shake.tween_property(root_layout, "position", original, 0.05)
    if cells.size() == SIZE and center.y >= 0 and center.y < cells.size() and center.x >= 0 and center.x < cells[center.y].size():
        var target_cell: Button = cells[center.y][center.x]
        target_cell.pivot_offset = target_cell.size / 2.0
        var burst := create_tween()
        burst.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        burst.tween_property(target_cell, "scale", Vector2(1.42, 1.42), 0.10)
        burst.tween_property(target_cell, "scale", Vector2.ONE, 0.20)

func _play_sfx(stream: AudioStream) -> void:
    if not sfx_enabled:
        return
    var player := AudioStreamPlayer.new()
    player.stream = stream
    player.volume_db = -7.0
    add_child(player)
    player.finished.connect(player.queue_free)
    player.play()

func _animate_sparky_idle(character: Control, strength: float = 0.025) -> void:
    # A soft breathing pulse with a tiny side-to-side sway keeps Sparky lively
    # without pulling attention away from the 9x9 board.
    character.pivot_offset = character.custom_minimum_size / 2.0
    var idle_tween := character.create_tween()
    idle_tween.set_loops()
    idle_tween.tween_property(character, "scale", Vector2.ONE * (1.0 + strength), 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    idle_tween.parallel().tween_property(character, "rotation", 0.012, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    idle_tween.tween_property(character, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    idle_tween.parallel().tween_property(character, "rotation", -0.012, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _sparky_reaction_values(reaction: String) -> Dictionary:
    # Small, readable reactions make Sparky feel responsive without obscuring play.
    match reaction:
        "cheer":
            return {"scale": Vector2(1.18, 0.88), "rotation": -0.10, "tint": Color("#FFE16A"), "duration": 0.16}
        "think":
            return {"scale": Vector2(0.94, 1.08), "rotation": 0.08, "tint": Color("#A5E8FF"), "duration": 0.20}
        "oops":
            return {"scale": Vector2(0.90, 1.12), "rotation": 0.12, "tint": Color("#FFB4A2"), "duration": 0.14}
        "mega":
            return {"scale": Vector2(1.24, 0.84), "rotation": -0.16, "tint": Color("#FFE16A"), "duration": 0.13}
        "victory":
            return {"scale": Vector2(1.20, 0.90), "rotation": -0.08, "tint": Color("#72E6A0"), "duration": 0.18}
        "encourage":
            return {"scale": Vector2(1.06, 0.96), "rotation": -0.04, "tint": Color("#A5E8FF"), "duration": 0.20}
        _:
            return {"scale": Vector2.ONE, "rotation": 0.0, "tint": Color.WHITE, "duration": 0.16}

func _react_sparky(reaction: String) -> void:
    if not is_instance_valid(active_sparky_art):
        return
    if sparky_reaction_tween != null and sparky_reaction_tween.is_running():
        sparky_reaction_tween.kill()
    var style := _sparky_reaction_values(reaction)
    sparky_reaction_tween = active_sparky_art.create_tween()
    sparky_reaction_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    sparky_reaction_tween.tween_property(active_sparky_art, "scale", style["scale"], float(style["duration"]))
    sparky_reaction_tween.parallel().tween_property(active_sparky_art, "rotation", float(style["rotation"]), float(style["duration"]))
    sparky_reaction_tween.parallel().tween_property(active_sparky_art, "modulate", style["tint"], float(style["duration"]))
    sparky_reaction_tween.tween_property(active_sparky_art, "scale", Vector2.ONE, 0.18)
    sparky_reaction_tween.parallel().tween_property(active_sparky_art, "rotation", 0.0, 0.18)
    sparky_reaction_tween.parallel().tween_property(active_sparky_art, "modulate", Color.WHITE, 0.18)

func _make_sparky_avatar(minimum_size: Vector2, badge_size: int) -> Control:
    # Keep the accessory visibly attached to Sparky in every screen, rather than
    # displaying it as a separate label beside the character.
    var avatar := Control.new()
    avatar.custom_minimum_size = minimum_size
    var art := TextureRect.new()
    art.texture = SPARKY_TEXTURE
    active_sparky_art = art
    art.pivot_offset = minimum_size / 2.0
    art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    var outfit_color: Color = OUTFIT_COLORS[equipped_outfit]
    art.modulate = Color.WHITE.lerp(outfit_color, 0.38)
    avatar.add_child(art)
    var accessory_icons := ["⭐", "👑", "🌙", "🥽", "🦸", "☄️", "☁️", "🪽", "🌈", "✨", "🎩", "👑", "⚡", "💎", "🌺", "🌌", "🏅", "🪄", "🔥", "💫"]
    var accessory_positions := [
        Vector2(0.48, 0.69), Vector2(0.52, 0.08), Vector2(0.29, 0.19), Vector2(0.50, 0.39),
        Vector2(0.18, 0.58), Vector2(0.52, 0.58), Vector2(0.50, 0.14), Vector2(0.82, 0.48),
        Vector2(0.66, 0.68), Vector2(0.50, 0.04), Vector2(0.50, 0.07), Vector2(0.52, 0.08),
        Vector2(0.67, 0.70), Vector2(0.50, 0.72), Vector2(0.50, 0.18), Vector2(0.50, 0.40),
        Vector2(0.50, 0.72), Vector2(0.83, 0.65), Vector2(0.34, 0.16), Vector2(0.50, 0.10)
    ]
    var accessory_colors := [
        Color("#FFE16A"), Color("#FFD166"), Color("#C4B5FD"), Color("#67E8F9"),
        Color("#FCA5A5"), Color("#FDBA74"), Color("#BAE6FD"), Color("#FDE68A"),
        Color("#F9A8D4"), Color("#E9D5FF"), Color("#D6B98C"), Color("#FDE68A"),
        Color("#FDE047"), Color("#67E8F9"), Color("#FB7185"), Color("#A7F3D0"),
        Color("#FCD34D"), Color("#C4B5FD"), Color("#FB923C"), Color("#E9D5FF")
    ]
    var badge := _make_label(accessory_icons[equipped_accessory], badge_size, accessory_colors[equipped_accessory])
    var badge_center: Vector2 = accessory_positions[equipped_accessory]
    badge.anchor_left = badge_center.x
    badge.anchor_right = badge_center.x
    badge.anchor_top = badge_center.y
    badge.anchor_bottom = badge_center.y
    badge.offset_left = -float(badge_size) * 0.5
    badge.offset_top = -float(badge_size) * 0.5
    badge.offset_right = float(badge_size) * 0.5
    badge.offset_bottom = float(badge_size) * 0.5
    badge.add_theme_color_override("font_shadow_color", Color("#24133F"))
    badge.add_theme_constant_override("shadow_offset_x", 2)
    badge.add_theme_constant_override("shadow_offset_y", 2)
    badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    avatar.add_child(badge)
    return avatar

func _make_layout() -> VBoxContainer:
    _make_background()
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 12)
    margin.add_theme_constant_override("margin_right", 12)
    margin.add_theme_constant_override("margin_top", 12)
    margin.add_theme_constant_override("margin_bottom", 10)
    add_child(margin)
    var layout := VBoxContainer.new()
    layout.add_theme_constant_override("separation", 12)
    layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
    margin.add_child(layout)
    root_layout = layout
    return layout

func _toggle_music() -> void:
    music_enabled = not music_enabled
    if music_enabled:
        music_player.play()
    else:
        music_player.stop()
    _save_progress()
    _show_settings()

func _toggle_sfx() -> void:
    sfx_enabled = not sfx_enabled
    _save_progress()
    _show_settings()

func _audio_settings_summary() -> String:
    return "Music: %s • Sound Effects: %s" % ["ON" if music_enabled else "OFF", "ON" if sfx_enabled else "OFF"]

func _make_scroll_region(layout: VBoxContainer) -> VBoxContainer:
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    layout.add_child(scroll)
    var content := VBoxContainer.new()
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content.add_theme_constant_override("separation", 10)
    scroll.add_child(content)
    return content

func _show_settings() -> void:
    await _clear_screen()
    var layout := _make_layout()
    layout.add_child(_make_label("⚙ SETTINGS", 32, Color("#FFD86B")))
    layout.add_child(_make_label("Choose the sounds that make your Sugar adventure feel right.", 17, Color("#D9C8FF")))
    layout.add_child(_make_label(_audio_settings_summary(), 20, Color("#FFE16A")))
    layout.add_child(_make_button("♫  MUSIC: %s" % ("ON" if music_enabled else "OFF"), _toggle_music, 52))
    layout.add_child(_make_button("♪  SOUND EFFECTS: %s" % ("ON" if sfx_enabled else "OFF"), _toggle_sfx, 52))
    layout.add_child(_make_button("⌂ BACK TO HOME", _show_home, 48))

func _show_home() -> void:
    await _clear_screen()
    var layout := _make_layout()
    layout.add_theme_constant_override("separation", 8)

    var home_scroll := ScrollContainer.new()
    home_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    home_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    home_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    layout.add_child(home_scroll)

    var content := VBoxContainer.new()
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content.add_theme_constant_override("separation", 12)
    home_scroll.add_child(content)

    # Bright Sugar Spark title treatment and a colourful hero panel make the
    # first screen feel like entering the game's own magical world.
    var logo := _make_label("✦ SUGAR SPARK ✦", 38, Color("#FFF1A8"))
    logo.add_theme_color_override("font_shadow_color", Color("#E94FAE"))
    logo.add_theme_constant_override("shadow_offset_x", 2)
    logo.add_theme_constant_override("shadow_offset_y", 3)
    content.add_child(logo)
    content.add_child(_make_label("2.0  •  MAGICAL MATCH-3 ADVENTURE", 17, Color("#9DF4FF")))
    content.add_child(_make_label("✧  WELCOME TO SUGAR VALLEY  ✧", 22, Color("#FF9ED4")))

    var hero := PanelContainer.new()
    hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var hero_style := StyleBoxFlat.new()
    hero_style.bg_color = Color("#6B2FC2")
    hero_style.set_corner_radius_all(28)
    hero_style.set_border_width_all(3)
    hero_style.border_color = Color("#FFE16A")
    hero_style.shadow_color = Color("#08051EAA")
    hero_style.shadow_size = 18
    hero_style.shadow_offset = Vector2(0, 7)
    hero.add_theme_stylebox_override("panel", hero_style)
    content.add_child(hero)

    var hero_content := VBoxContainer.new()
    hero_content.add_theme_constant_override("separation", 5)
    hero_content.add_theme_constant_override("margin_top", 10)
    hero_content.add_theme_constant_override("margin_bottom", 10)
    hero.add_child(hero_content)

    var sparky_avatar := _make_sparky_avatar(Vector2(220, 270), 38)
    sparky_avatar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    hero_content.add_child(sparky_avatar)
    _animate_sparky_idle(sparky_avatar, 0.035)
    hero_content.add_child(_make_label("⭐  SPARKY  ⭐", 25, Color("#FFE16A")))
    hero_content.add_child(_make_label("Your magical match-3 buddy!", 17, Color("#BDF7FF")))
    hero_content.add_child(_make_label("Ready to make some magic, Champion?", 18, Color("#FFF0FA")))

    var stats := PanelContainer.new()
    var stats_style := StyleBoxFlat.new()
    stats_style.bg_color = Color("#214F9A")
    stats_style.set_corner_radius_all(18)
    stats_style.set_border_width_all(2)
    stats_style.border_color = Color("#9AF4D0")
    stats.add_theme_stylebox_override("panel", stats_style)
    content.add_child(stats)
    var stats_label := _make_label("🏆 LEVEL %d     🪙 %d     💎 %d     ⭐ %d" % [unlocked_level, coins, gems, stars], 17, Color("#FFF4B8"))
    stats.add_child(stats_label)

    var play_button := _make_button("▶  LET'S PLAY!  •  LEVEL %d" % unlocked_level, _start_level, 72)
    play_button.add_theme_font_size_override("font_size", 22)
    content.add_child(play_button)
    if session_available:
        var resume_button := _make_button("⏵  RESUME MY ADVENTURE", _resume_saved_game, 58)
        resume_button.add_theme_font_size_override("font_size", 20)
        content.add_child(resume_button)

    content.add_child(_make_button("🗺  EXPLORE SUGAR VALLEY", _show_map, 54))
    content.add_child(_make_button("🎁  DAILY SPARK REWARD", _show_daily_reward, 52))
    content.add_child(_make_button("🎒  SPARKY & REWARDS", _show_rewards, 52))
    content.add_child(_make_button("❔  HOW TO PLAY", _show_help, 50))
    content.add_child(_make_button("⚙  SETTINGS", _show_settings, 48))
    content.add_child(_make_label("MATCH  •  DISCOVER  •  SHINE", 16, Color("#A9F5FF")))

func _resume_saved_game() -> void:
    if not _can_resume_saved_game():
        session_available = false
        _show_home()
        return
    game_active = true
    session_available = false
    selected = Vector2i(-1, -1)
    last_swap_to = Vector2i(-1, -1)
    _show_game(false)

func _show_map(reset_to_latest: bool = true) -> void:
    await _clear_screen()
    var max_page := _map_max_page()
    if reset_to_latest:
        map_page = clampi(int((unlocked_level - 1) / MAP_PAGE_SIZE), 0, max_page)
    map_page = clampi(map_page, 0, max_page)
    var page_bounds := _map_page_bounds(map_page)
    var layout := _make_layout()
    layout.add_child(_make_label("✦ SUGAR VALLEY ✦", 34, Color("#FFD86B")))
    var chapter_names := ["Sparkling Meadow", "Crystal Caves", "Moonlit Sugar", "Rainbow Summit", "Golden Galaxy", "Frosted Forest", "Jelly Lagoon", "Starlight Harbor", "Crystal Canyon", "Aurora Heights", "Sugar Blossom Bay", "Celestial Palace"]
    var chapter_index := int((unlocked_level - 1) / 100) % chapter_names.size()
    var stage_number := int((unlocked_level - 1) / 100) + 1
    layout.add_child(_make_label("WORLD %d  •  %s" % [stage_number, chapter_names[chapter_index]], 20, Color("#A5E8FF")))
    layout.add_child(_make_label("👾 STAGE VILLAIN: %s  •  BOSS GATES EVERY 5 LEVELS" % _stage_villain_name(stage_number), 16, Color("#FF9ACD")))
    var map_progress := ProgressBar.new()
    map_progress.custom_minimum_size = Vector2(0, 14)
    map_progress.min_value = 0
    map_progress.max_value = 100
    map_progress.value = float(unlocked_level % 100) if unlocked_level % 100 != 0 else 100.0
    map_progress.show_percentage = false
    var map_progress_bg := StyleBoxFlat.new()
    map_progress_bg.bg_color = Color("#25183F")
    map_progress_bg.set_corner_radius_all(8)
    var map_progress_fill := StyleBoxFlat.new()
    map_progress_fill.bg_color = Color("#55D6FF")
    map_progress_fill.set_corner_radius_all(8)
    map_progress.add_theme_stylebox_override("background", map_progress_bg)
    map_progress.add_theme_stylebox_override("fill", map_progress_fill)
    layout.add_child(map_progress)
    layout.add_child(_make_label("✧ Unlocked %d / %d   •   World %d/%d ✧" % [unlocked_level, _level_cap(), map_page + 1, max_page + 1], 15, Color("#D9C8FF")))
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    layout.add_child(scroll)
    # Sugar Valley is presented as a winding level trail, not a spreadsheet-like tile grid.
    var trail := VBoxContainer.new()
    trail.add_theme_constant_override("separation", 10)
    trail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(trail)
    var first_row := int((page_bounds.x - 1) / 5)
    var last_row := int((page_bounds.y - 1) / 5)
    for row_number in range(first_row, last_row + 1):
        var path_row := HBoxContainer.new()
        path_row.add_theme_constant_override("separation", 8)
        path_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        trail.add_child(path_row)
        var row_start := row_number * 5 + 1
        var row_end := mini(row_start + 4, page_bounds.y)
        var row_levels: Array[int] = []
        for number in range(maxi(row_start, page_bounds.x), row_end + 1):
            row_levels.append(number)
        if row_number % 2 == 1:
            row_levels.reverse()
        for number in row_levels:
            var b := Button.new()
            b.disabled = not _level_is_selectable(number, unlocked_level)
            var map_state := _level_map_state_text(number, unlocked_level)
            if map_state == "LOCKED":
                b.text = "🔒"
            elif number % 5 == 0:
                var villain_name := _stage_villain_name(int((number - 1) / 100) + 1)
                b.text = _boss_level_button_text(number)
                b.tooltip_text = "Boss Level • " + villain_name
            elif map_state == "CLEARED":
                b.text = "★\n%d" % number
            else:
                b.text = "✧\n%d" % number
            # Bigger trail nodes with clear star/current-level symbols improve
            # touch targets and make progress readable on portrait phones.
            b.custom_minimum_size = Vector2(62, 68)
            b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            b.add_theme_font_size_override("font_size", 17 if number % 5 == 0 else 19)
            _style_level_map_button(b, number)
            b.tooltip_text = _level_map_tooltip(number)
            b.pressed.connect(func(): _start_selected_level(number))
            path_row.add_child(b)
        if row_number < last_row:
            var trail_link := _make_label("✧  ·  ✦  ·  ✧  ·  ✦  ·  ✧", 15, Color("#8C76B8"))
            trail_link.custom_minimum_size = Vector2(0, 18)
            trail.add_child(trail_link)
    var page_controls := HBoxContainer.new()
    var previous_button := _make_button("‹ PREVIOUS", func(): _change_map_page(-1), 44)
    previous_button.disabled = map_page <= 0
    page_controls.add_child(previous_button)
    page_controls.add_child(_make_label("%d–%d" % [page_bounds.x, page_bounds.y], 15, Color("#FFE16A")))
    var next_button := _make_button("NEXT ›", func(): _change_map_page(1), 44)
    next_button.disabled = map_page >= max_page
    page_controls.add_child(next_button)
    layout.add_child(page_controls)
    layout.add_child(_make_button("⌂ HOME", _show_home, 48))

func _level_map_tooltip(number: int) -> String:
    if number > unlocked_level:
        return "Level %d • Locked. Complete Level %d to unlock this path." % [number, number - 1]
    if number < unlocked_level:
        return "Level %d • Completed. Tap to replay this challenge." % number
    if number % 5 == 0:
        return "Level %d • Boss encounter: %s • Current frontier. Tap to challenge!" % [number, _stage_villain_name(int((number - 1) / 100) + 1)]
    return "Level %d • Your current frontier. Tap to play!" % number

func _style_level_map_button(button: Button, number: int) -> void:
    # Distinguish cleared, current-frontier and locked nodes at a glance.
    var base := StyleBoxFlat.new()
    # Round, luminous level markers read as trail nodes on portrait mobile screens.
    base.set_corner_radius_all(25)
    base.set_border_width_all(2)
    base.shadow_color = Color("#160A2A99")
    base.shadow_size = 5
    base.shadow_offset = Vector2(0, 3)
    var state := _level_map_state_text(number, unlocked_level)
    if state == "LOCKED":
        base.bg_color = Color("#302448")
        base.border_color = Color("#65547D")
        button.add_theme_color_override("font_color", Color("#B9A8D0"))
    elif state == "CLEARED":
        base.bg_color = Color("#245B73")
        base.border_color = Color("#55D6FF")
        button.add_theme_color_override("font_color", Color("#E8FAFF"))
    else:
        base.bg_color = Color("#6B4A19")
        base.border_color = Color("#FFE16A")
        button.add_theme_color_override("font_color", Color("#FFF5C2"))
    if number == unlocked_level:
        base.set_border_width_all(4)
    var hover := base.duplicate()
    hover.bg_color = base.bg_color.lightened(0.16)
    var pressed := base.duplicate()
    pressed.bg_color = base.bg_color.darkened(0.18)
    var focus := base.duplicate()
    focus.set_border_width_all(3)
    focus.border_color = Color("#FFFFFF")
    button.add_theme_stylebox_override("normal", base)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("focus", focus)

func _map_max_page() -> int:
    var preview_end := mini(_level_cap(), unlocked_level + 20)
    return maxi(0, int((preview_end - 1) / MAP_PAGE_SIZE))

func _map_page_bounds(page: int) -> Vector2i:
    var safe_page := clampi(page, 0, _map_max_page())
    var first_level := safe_page * MAP_PAGE_SIZE + 1
    var preview_frontier := mini(_level_cap(), unlocked_level + 20)
    var last_level := mini(_level_cap(), first_level + MAP_PAGE_SIZE - 1)
    if first_level > preview_frontier:
        return Vector2i(first_level, first_level - 1)
    return Vector2i(first_level, mini(last_level, preview_frontier))

func _change_map_page(delta: int) -> void:
    map_page = clampi(map_page + delta, 0, _map_max_page())
    _show_map(false)

func _help_rules_text() -> String:
    return "MOVE & MATCH\n• Tap a Sugar piece, then tap a neighbour to swap—or swipe across the board.\n• Match 3+ identical shapes. Matches clear pieces, gravity drops new Sugar, and cascades can trigger extra matches.\n\nLEVEL GOAL\n• Read the objective at the top: collect any Sugar or the named colour. Finish it before moves reach zero.\n• Stone blockers cannot be swapped or collected directly; clear nearby Sugar to crack them.\n\nSPECIAL SUGAR\n• 4 in a line → STRIPED (row/column blast).\n• 5 in a line → RAINBOW (clears a chosen colour).\n• T/L shape → WRAPPED (area blast).\n• Bigger patterns may create FIRE, LIGHTNING, CRYSTAL BOMB or rare MAGIC STAR.\n• Swap a special piece to activate it; swap two specials together for a combo blast.\n\nBOOSTERS & PROGRESS\n• Shuffle opens at Level 20, Hammer at 50, Rainbow Burst at 100, Crystal Nova at 250.\n• Boosters are limited-use—check your inventory before spending one.\n• Stars and Gold Coins are level rewards; Gems are rarer. Every fifth level features a villain encounter, with a stage guardian theme across each 100-level world.\n\nNEED A TIP?\n• Tap the ? button during a level for this guide. Sparky's hint highlights a useful swap when you're stuck."

func _show_help() -> void:
    var was_in_game := game_active
    await _clear_screen()
    var layout := _make_layout()
    layout.add_child(_make_label("HOW TO PLAY", 30, Color("#FFD86B")))
    var guide_content := _make_scroll_region(layout)
    guide_content.add_child(_make_label(_help_rules_text(), 18, Color("#E9E0FF")))
    layout.add_child(_make_button("GOT IT — LET'S PLAY", func(): _return_from_help(was_in_game)))
    layout.add_child(_make_button("⌂ HOME", _show_home, 46))

func _return_from_help(was_in_game: bool) -> void:
    if was_in_game:
        _show_game(false)
    else:
        _show_home()

func _show_rewards() -> void:
    await _clear_screen()
    var layout := _make_layout()
    layout.add_child(_make_label("SPARKY'S REWARDS & WARDROBE", 30, Color("#FFD86B")))
    layout.add_child(_make_label("⭐ Stars: %d     🪙 Gold Coins: %d     💎 Gems: %d" % [stars, coins, gems], 18))
    layout.add_child(_make_label("BOOSTER INVENTORY\nShuffle: %d  •  Hammer: %d\nRainbow: %d  •  Crystal Nova: %d" % [booster_counts["shuffle"], booster_counts["hammer"], booster_counts["rainbow"], booster_counts["nova"]], 17, Color("#D9C8FF")))
    var preview := PanelContainer.new()
    var preview_style := StyleBoxFlat.new()
    preview_style.bg_color = OUTFIT_COLORS[equipped_outfit].darkened(0.55)
    preview_style.set_corner_radius_all(14)
    preview.add_theme_stylebox_override("panel", preview_style)
    var preview_row := HBoxContainer.new()
    var preview_avatar := _make_sparky_avatar(Vector2(108, 138), 31)
    preview_row.add_child(preview_avatar)
    var preview_text := _make_label("✨ SPARKY STYLE PREVIEW ✨\n%s\n%s" % [OUTFIT_NAMES[equipped_outfit], ACCESSORY_NAMES[equipped_accessory]], 21, Color("#FFE16A"))
    preview_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    preview_row.add_child(preview_text)
    preview.add_child(preview_row)
    layout.add_child(preview)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    layout.add_child(scroll)
    var wardrobe := VBoxContainer.new()
    wardrobe.add_theme_constant_override("separation", 8)
    wardrobe.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(wardrobe)
    wardrobe.add_child(_make_label("12 SPARKY OUTFITS", 23, Color("#FFD86B")))
    for i in range(OUTFIT_NAMES.size()):
        var index := i
        var owned := (owned_outfits & (1 << index)) != 0
        var price := 250 + index * 175
        var status := _wardrobe_status_text(owned, equipped_outfit == index, price)
        var button := _make_button("%s  •  %s" % [OUTFIT_NAMES[index], status], func(): _choose_outfit(index), 52)
        var outfit_style := StyleBoxFlat.new()
        outfit_style.bg_color = OUTFIT_COLORS[index].darkened(0.58)
        outfit_style.set_corner_radius_all(14)
        outfit_style.set_border_width_all(2)
        outfit_style.border_color = OUTFIT_COLORS[index].lightened(0.18)
        var outfit_hover := outfit_style.duplicate()
        outfit_hover.bg_color = OUTFIT_COLORS[index].darkened(0.38)
        button.add_theme_stylebox_override("normal", outfit_style)
        button.add_theme_stylebox_override("hover", outfit_hover)
        button.add_theme_stylebox_override("pressed", outfit_hover)
        button.add_theme_color_override("font_color", Color("#FFF8E8"))
        button.disabled = not owned and coins < price
        wardrobe.add_child(button)
    wardrobe.add_child(_make_label("20 ACCESSORIES", 23, Color("#FFD86B")))
    for i in range(ACCESSORY_NAMES.size()):
        var index := i
        var owned := (owned_accessories & (1 << index)) != 0
        var price := 100 + index * 65
        var status := _wardrobe_status_text(owned, equipped_accessory == index, price)
        var accessory_icons := ["⭐", "👑", "🌙", "🥽", "🦸", "☄️", "☁️", "🪽", "🌈", "✨", "🎩", "👑", "⚡", "💎", "🌺", "🌌", "🏅", "🪄", "🔥", "💫"]
        var button := _make_button("%s  %s — %s" % [accessory_icons[index], ACCESSORY_NAMES[index], status], func(): _choose_accessory(index), 50)
        button.disabled = not owned and coins < price
        wardrobe.add_child(button)
    layout.add_child(_make_label("Equipped style is previewed above and saved on this device. Costume-specific character artwork is still a separate art task.", 13, Color("#D9C8FF")))
    layout.add_child(_make_button("⌂ HOME", _show_home, 48))

func _choose_outfit(index: int) -> void:
    if index < 0 or index >= OUTFIT_NAMES.size():
        return
    var bit := 1 << index
    if (owned_outfits & bit) == 0:
        var price := 250 + index * 175
        if coins < price:
            return
        coins -= price
        owned_outfits |= bit
    equipped_outfit = index
    _save_progress()
    _show_rewards()

func _choose_accessory(index: int) -> void:
    if index < 0 or index >= ACCESSORY_NAMES.size():
        return
    var bit := 1 << index
    if (owned_accessories & bit) == 0:
        var price := 100 + index * 65
        if coins < price:
            return
        coins -= price
        owned_accessories |= bit
    equipped_accessory = index
    _save_progress()
    _show_rewards()

func _stage_villain_name(stage_number: int) -> String:
    var villains := ["Choco Doom", "Jelly Jinx", "Lord Licorice"]
    return villains[(maxi(1, stage_number) - 1) % villains.size()]

func _boss_level_button_text(level_number: int) -> String:
    return "👑\n%d" % level_number

func _boss_banner_text(boss_name: String, boss_line: String) -> String:
    return "👑 BOSS ENCOUNTER: %s\n%s" % [boss_name, boss_line]

func _boss_index_for_level(level_number: int) -> int:
    # Keep every boss gate inside a 100-level world aligned with that world's guardian.
    return int((level_number - 1) / 100) % 3 if level_number > 0 and level_number % 5 == 0 else -1

func _boss_move_penalty(level_number: int) -> int:
    return 3 if _boss_index_for_level(level_number) == 1 else 0

func _boss_target_bonus(level_number: int) -> int:
    return 15 if _boss_index_for_level(level_number) == 2 else 0

func _boss_extra_obstacles(level_number: int) -> int:
    # Choco Doom reinforces the board from the first obstacle-capable encounter.
    return 3 if _boss_index_for_level(level_number) == 0 and level_number >= 10 else 0

func _start_level() -> void:
    _start_selected_level(unlocked_level)

func _reset_level_state(value: int) -> void:
    var requested_level := clampi(value, 1, unlocked_level)
    if requested_level != level:
        failed_attempts = 0
    level = requested_level
    score = 0
    # Keep late-game goals demanding but achievable on the 9×9 board.
    moves = _level_move_budget(level)
    collected = 0
    target_type = -1
    if level % 4 == 0:
        target_type = int(level / 4 - 1) % TYPES.size()
        target = _level_target_for_level(level, true)
    else:
        target = _level_target_for_level(level)
    moves = maxi(15, moves - _boss_move_penalty(level))
    target += _boss_target_bonus(level)
    selected = Vector2i(-1, -1)
    last_swap_to = Vector2i(-1, -1)
    specials.clear()
    game_active = true
    session_available = false

func _start_selected_level(value: int) -> void:
    _reset_level_state(value)
    _show_game()

func _sugar_piece_tooltip(piece: int, special_kind: String = "") -> String:
    if piece < 0 or piece >= TYPE_NAMES.size():
        return "Stone blocker • cannot be swapped. Clear nearby Sugar to break its barrier."
    var base: String = TYPE_NAMES[piece] + " Sugar crystal"
    var power_lines := {"striped": "clears a full row or column", "wrapped": "bursts nearby Sugar in a wide blast", "rainbow": "clears a colour when swapped", "fire": "burns a nearby cluster", "lightning": "chains lightning through the board", "crystal_bomb": "shatters a large crystal area", "magic_star": "rare star power clears a huge area"}
    if special_kind == "":
        return base + " • tap a neighbouring piece to swap"
    return base + " • " + special_kind.replace("_", " ").capitalize() + " " + str(power_lines.get(special_kind, "special Sugar power")) + " • swap to activate"

func _chapter_banner_text(level_number: int) -> String:
    var chapter := maxi(1, int((maxi(1, level_number) - 1) / 100) + 1)
    var chapter_names := ["Sparkling Meadow", "Crystal Caves", "Moonlit Sugar", "Rainbow Summit", "Golden Galaxy", "Frosted Forest", "Jelly Lagoon", "Starlight Harbor", "Crystal Canyon", "Aurora Heights", "Sugar Blossom Bay", "Celestial Palace"]
    return "SUGAR VALLEY • CHAPTER %d: %s" % [chapter, chapter_names[(chapter - 1) % chapter_names.size()]]

func _moves_pressure_text(remaining_moves: int) -> String:
    if remaining_moves <= 3:
        return "CRITICAL"
    if remaining_moves <= 7:
        return "CAREFUL"
    return "STEADY"

func _objective_type_name(type_index: int) -> String:
    if type_index < 0 or type_index >= TYPE_NAMES.size():
        return "ANY SUGAR"
    return TYPE_NAMES[type_index] + " SUGAR"

func _combo_feedback_text(chain: int, points_earned: int) -> String:
    var safe_chain := maxi(1, chain)
    var safe_points := maxi(0, points_earned)
    if safe_chain >= 5:
        return "✨ MEGA SUGAR RUSH! %d× COMBO • +%d POINTS!" % [safe_chain, safe_points]
    if safe_chain >= 3:
        return "🔥 SUGAR RUSH! %d× COMBO • +%d POINTS!" % [safe_chain, safe_points]
    return "🌟 SWEET CASCADE! %d× COMBO • +%d POINTS!" % [safe_chain, safe_points]

func _boss_encounter_info(level_number: int) -> Dictionary:
    if level_number <= 0 or level_number % 5 != 0:
        return {"is_boss": false, "name": "", "clue": ""}
    var names := ["Choco Doom", "Jelly Jinx", "Lord Licorice"]
    var clues := ["Watch for stone defenses around the board.", "Save moves: this foe makes the challenge tighter.", "Plan your colour goal and collect carefully."]
    var index := int(level_number / 5 - 1) % names.size()
    return {"is_boss": true, "name": names[index], "clue": clues[index]}

func _wardrobe_status_text(is_owned: bool, is_equipped: bool, price: int) -> String:
    if is_equipped:
        return "✓ EQUIPPED"
    if is_owned:
        return "OWNED • TAP TO WEAR"
    return "UNLOCK • %d COINS" % maxi(0, price)

func _adaptive_hint_text(attempts: int) -> String:
    var safe_attempts := clampi(attempts, 0, 1000000)
    if safe_attempts >= 15:
        return "extra help is ready: here's a champion tip—set up matches near the bottom for cascading Sugar."
    if safe_attempts >= 10:
        return "extra help is ready: try the lower rows to build a cascade, or tap Sparky for a swap hint."
    return "Keep experimenting; Sparky can help when a level gets tricky."

func _daily_streak_status_text(streak: int) -> String:
    var safe_streak := clampi(streak, 0, 36500)
    if safe_streak == 0:
        return "Start your daily Spark streak today and earn a growing gift!"
    if safe_streak >= 36500:
        return "Amazing! You've reached the 36500 days maximum streak."
    if safe_streak % 7 == 0:
        return "Daily streak milestone reached—bonus Gem earned!"
    var days_left := 7 - (safe_streak % 7)
    return "Keep your streak: %d more day%s until the bonus Gem milestone." % [days_left, "" if days_left == 1 else "s"]

func _combo_score_multiplier(chain: int) -> int:
    return clampi(chain, 1, 10)

func _level_move_budget(level_number: int) -> int:
    return maxi(20, 30 - int(maxi(1, level_number) / 100))

func _level_star_rating(remaining_moves: int) -> int:
    if remaining_moves >= 12:
        return 3
    if remaining_moves >= 5:
        return 2
    return 1

func _boss_victory_gem_reward(level_number: int, rating: int) -> int:
    return 1 if level_number > 0 and level_number % 5 == 0 and rating >= 2 else 0

func _booster_inventory_text(count: int) -> String:
    return "%d AVAILABLE" % clampi(count, 0, 9999)

func _chapter_progress_text(level_number: int) -> String:
    var safe_level := clampi(level_number, 1, 5000)
    var chapter_start := int((safe_level - 1) / 100) * 100 + 1
    var chapter_end := mini(chapter_start + 99, 5000)
    return "LEVEL %d / %d • CHAPTER %d" % [safe_level, chapter_end, int((safe_level - 1) / 100) + 1]

func _retry_hint_tier(attempts: int) -> int:
    var safe_attempts := maxi(0, attempts)
    if safe_attempts >= 15:
        return 2
    if safe_attempts >= 10:
        return 1
    return 0

func _safe_progress_frontier(requested_level: int) -> int:
    return clampi(requested_level, 1, _level_cap())

func _level_is_selectable(level_number: int, frontier: int) -> bool:
    var safe_frontier := clampi(frontier, 1, 5000)
    return level_number >= 1 and level_number <= safe_frontier and level_number <= _level_cap()

func _level_map_state_text(level_number: int, frontier: int) -> String:
    if not _level_is_selectable(level_number, frontier):
        return "LOCKED"
    if level_number < frontier:
        return "CLEARED"
    return "CURRENT"

func _next_level_after_victory(completed_level: int, frontier: int) -> int:
    var safe_frontier := clampi(frontier, 1, _level_cap())
    var safe_completed := clampi(completed_level, 1, safe_frontier)
    return mini(_level_cap(), maxi(1, safe_completed + 1))

func _objective_completion_text(current: int, required: int) -> String:
    var safe_required := maxi(1, required)
    var safe_current := clampi(current, 0, safe_required)
    if safe_current >= safe_required:
        return "OBJECTIVE COMPLETE • %d / %d" % [safe_current, safe_required]
    return "OBJECTIVE %d%% • %d / %d" % [int(float(safe_current) / float(safe_required) * 100.0), safe_current, safe_required]

func _score_coin_bonus(score_value: int) -> int:
    return clampi(int(maxi(0, score_value) / 100), 0, 20000000)

func _show_game(rebuild_board: bool = true) -> void:
    await _clear_screen()
    var layout := _make_layout()
    layout.add_theme_constant_override("separation", 8)

    # Compact fixed portrait layout: the board owns the screen, not a scroll view.
    var top := HBoxContainer.new()
    top.add_theme_constant_override("separation", 6)
    var level_label := _make_label("SUGAR VALLEY  •  LEVEL %d" % level, 21, Color("#FFD86B"))
    level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top.add_child(level_label)
    var valley_button := _make_button("⌂", _show_map, 34)
    valley_button.custom_minimum_size.x = 42
    valley_button.size_flags_horizontal = Control.SIZE_SHRINK_END
    valley_button.add_theme_font_size_override("font_size", 18)
    top.add_child(valley_button)
    var pause_button := _make_button("Ⅱ", _pause_game, 34)
    pause_button.custom_minimum_size.x = 42
    pause_button.size_flags_horizontal = Control.SIZE_SHRINK_END
    top.add_child(pause_button)
    var help_button := _make_button("?", _show_help, 34)
    help_button.custom_minimum_size.x = 42
    help_button.size_flags_horizontal = Control.SIZE_SHRINK_END
    top.add_child(help_button)
    layout.add_child(top)

    var wallet := _make_label("🪙 %d       💎 %d       ⭐ %d" % [coins, gems, stars], 18, Color("#D9C8FF"))
    wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    layout.add_child(wallet)

    var hud := HBoxContainer.new()
    hud.add_theme_constant_override("separation", 8)
    score_label = _make_label("SCORE  %d" % score, 21, Color.WHITE)
    score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    moves_label = _make_label("MOVES  %d" % moves, 21, _moves_status_color())
    moves_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    moves_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hud.add_child(score_label)
    hud.add_child(moves_label)
    layout.add_child(hud)

    goal_label = _make_label(_level_objective_text(), 20, Color("#FFE16A"))
    goal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    layout.add_child(goal_label)
    objective_progress = ProgressBar.new()
    objective_progress.custom_minimum_size = Vector2(0, 13)
    objective_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    objective_progress.min_value = 0
    objective_progress.max_value = 100
    objective_progress.show_percentage = false
    objective_progress.value = _objective_progress_percent()
    var progress_background := StyleBoxFlat.new()
    progress_background.bg_color = Color("#25183F")
    progress_background.set_corner_radius_all(8)
    var progress_fill := StyleBoxFlat.new()
    progress_fill.bg_color = Color("#72E6A0")
    progress_fill.set_corner_radius_all(8)
    objective_progress.add_theme_stylebox_override("background", progress_background)
    objective_progress.add_theme_stylebox_override("fill", progress_fill)
    layout.add_child(objective_progress)

    board_panel = PanelContainer.new()
    board_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color("#261747")
    panel_style.set_corner_radius_all(10)
    panel_style.set_border_width_all(2)
    panel_style.border_color = Color("#9877D6")
    board_panel.add_theme_stylebox_override("panel", panel_style)
    layout.add_child(board_panel)

    grid = GridContainer.new()
    grid.columns = SIZE
    grid.add_theme_constant_override("h_separation", 2)
    grid.add_theme_constant_override("v_separation", 2)
    board_panel.add_child(grid)
    if rebuild_board:
        _create_board()
    else:
        _create_board_cells()

    # Sparky is a slim companion strip; no large panel competes with the board.
    var sparky_row := HBoxContainer.new()
    sparky_row.add_theme_constant_override("separation", 5)
    var sparky_avatar := _make_sparky_avatar(Vector2(92, 100), 27)
    sparky_row.add_child(sparky_avatar)
    _animate_sparky_idle(sparky_avatar, 0.015)
    message_label = _make_label("Sparky: Let's make some magic!", 18, Color("#FFD86B"))
    message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    sparky_row.add_child(message_label)
    layout.add_child(sparky_row)

    # One compact booster rail replaces the oversized three-button footer.
    var tools := HBoxContainer.new()
    tools.add_theme_constant_override("separation", 4)
    var hint_button := _make_button("✦ HINT", _give_hint, 42)
    hint_button.add_theme_font_size_override("font_size", 11)
    tools.add_child(hint_button)
    var shuffle_unlocked := _is_booster_unlocked("shuffle")
    var shuffle_button := _make_button("↻ %d" % booster_counts["shuffle"] if shuffle_unlocked else "🔒20", _use_shuffle, 42)
    shuffle_button.disabled = not shuffle_unlocked
    shuffle_button.add_theme_font_size_override("font_size", 11)
    tools.add_child(shuffle_button)
    var hammer_unlocked := _is_booster_unlocked("hammer")
    var hammer_button := _make_button("⌑ %d" % booster_counts["hammer"] if hammer_unlocked else "🔒50", _use_hammer, 42)
    hammer_button.disabled = not hammer_unlocked
    hammer_button.add_theme_font_size_override("font_size", 11)
    tools.add_child(hammer_button)
    var rainbow_available := _is_booster_unlocked("rainbow") and rainbow_unlocked
    var rainbow_button := _make_button("🌈 %d" % booster_counts["rainbow"] if rainbow_available else "🔒100", _use_rainbow_burst, 42)
    rainbow_button.disabled = not rainbow_available
    rainbow_button.add_theme_font_size_override("font_size", 11)
    tools.add_child(rainbow_button)
    var nova_available := _is_booster_unlocked("nova") and nova_unlocked
    var nova_button := _make_button("💎 %d" % booster_counts["nova"] if nova_available else "🔒250", _use_crystal_nova, 42)
    nova_button.disabled = not nova_available
    nova_button.add_theme_font_size_override("font_size", 11)
    tools.add_child(nova_button)
    layout.add_child(tools)

    # Keep the full 9x9 board inside the portrait width on narrow phones.
    var viewport_width := get_viewport_rect().size.x
    var cell_size := clampf((viewport_width - 58.0) / SIZE, 30.0, 72.0)
    for row in cells:
        for cell in row:
            cell.custom_minimum_size = Vector2(cell_size, cell_size)

func _pause_game_state() -> void:
    game_active = false
    selected = Vector2i(-1, -1)

func _resume_game_state() -> void:
    game_active = true
    selected = Vector2i(-1, -1)

func _pause_game() -> void:
    if not game_active:
        return
    _pause_game_state()
    session_available = true
    _save_progress()
    _show_pause()

func _show_pause() -> void:
    await _clear_screen()
    var layout := _make_layout()
    layout.add_child(_make_label("⏸ GAME PAUSED", 32, Color("#FFD86B")))
    layout.add_child(_make_label("Level %d • Score %d • %d moves left" % [level, score, moves], 19, Color("#D9C8FF")))
    layout.add_child(_make_label("Your Sugar board is safely preserved.", 17, Color("#FFE16A")))
    layout.add_child(_make_button("▶ RESUME GAME", _resume_game, 60))
    layout.add_child(_make_button("↻ RESTART LEVEL", func(): _start_selected_level(level), 52))
    layout.add_child(_make_button("SUGAR VALLEY MAP", _show_map, 52))
    layout.add_child(_make_button("HOME", _show_home, 52))

func _resume_game() -> void:
    if game_active:
        return
    _resume_game_state()
    _show_game(false)

func _standard_obstacle_formation(level_number: int) -> Array[Vector2i]:
    # Regular milestones rotate through eight authored blocker patterns, giving
    # each chapter a distinct tactical lane layout.
    var formations := [
        [Vector2i(4, 3), Vector2i(5, 3), Vector2i(3, 4), Vector2i(6, 4), Vector2i(3, 5), Vector2i(6, 5), Vector2i(4, 6), Vector2i(5, 6), Vector2i(4, 4), Vector2i(5, 5), Vector2i(4, 5), Vector2i(5, 4)],
        [Vector2i(3, 3), Vector2i(6, 3), Vector2i(3, 4), Vector2i(6, 4), Vector2i(3, 5), Vector2i(6, 5), Vector2i(3, 6), Vector2i(6, 6), Vector2i(2, 4), Vector2i(7, 4), Vector2i(2, 5), Vector2i(7, 5)],
        [Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3), Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6), Vector2i(7, 6)],
        [Vector2i(2, 3), Vector2i(4, 3), Vector2i(6, 3), Vector2i(3, 4), Vector2i(5, 4), Vector2i(7, 4), Vector2i(2, 5), Vector2i(4, 5), Vector2i(6, 5), Vector2i(3, 6), Vector2i(5, 6), Vector2i(7, 6)],
        [Vector2i(2, 3), Vector2i(7, 3), Vector2i(2, 4), Vector2i(7, 4), Vector2i(2, 5), Vector2i(7, 5), Vector2i(3, 4), Vector2i(6, 4), Vector2i(3, 5), Vector2i(6, 5), Vector2i(4, 6), Vector2i(5, 6)],
        [Vector2i(2, 3), Vector2i(3, 3), Vector2i(6, 3), Vector2i(7, 3), Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5), Vector2i(2, 6), Vector2i(3, 6), Vector2i(6, 6), Vector2i(7, 6)],
        [Vector2i(4, 2), Vector2i(5, 2), Vector2i(3, 3), Vector2i(6, 3), Vector2i(2, 4), Vector2i(7, 4), Vector2i(2, 5), Vector2i(7, 5), Vector2i(3, 6), Vector2i(6, 6), Vector2i(4, 7), Vector2i(5, 7)],
        [Vector2i(2, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(7, 3), Vector2i(3, 4), Vector2i(6, 4), Vector2i(3, 5), Vector2i(6, 5), Vector2i(2, 6), Vector2i(4, 6), Vector2i(5, 6), Vector2i(7, 6)]
    ]
    var selected: Array = formations[int(level_number / 5) % formations.size()]
    var obstacle_count := mini(2 + int(level_number / 25), 12)
    var result: Array[Vector2i] = []
    for obstacle in selected:
        if result.size() >= obstacle_count:
            break
        result.append(obstacle)
    return result

func _create_board() -> void:
    board.clear()
    specials.clear()
    for y in range(SIZE):
        var row: Array = []
        for x in range(SIZE):
            var piece := randi_range(0, TYPES.size() - 1)
            while (x >= 2 and row[x - 1] == piece and row[x - 2] == piece) or (y >= 2 and board[y - 1][x] == piece and board[y - 2][x] == piece):
                piece = randi_range(0, TYPES.size() - 1)
            row.append(piece)
        board.append(row)
    var blocker_positions: Array[Vector2i] = []
    if level >= 10:
        var boss_obstacles := _boss_extra_obstacles(level)
        var obstacle_count := mini(2 + int(level / 25) + boss_obstacles, 12)
        if level % 5 == 0:
            # Every boss encounter receives an authored layout so each villain
            # changes the tactical lanes, not only the HUD banner.
            var formations := [
                [Vector2i(4, 3), Vector2i(5, 3), Vector2i(3, 4), Vector2i(6, 4), Vector2i(3, 5), Vector2i(6, 5), Vector2i(4, 6), Vector2i(5, 6), Vector2i(4, 4), Vector2i(5, 5), Vector2i(4, 5), Vector2i(5, 4)],
                [Vector2i(3, 3), Vector2i(6, 3), Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5), Vector2i(3, 6), Vector2i(6, 6), Vector2i(2, 4), Vector2i(7, 4), Vector2i(2, 5), Vector2i(7, 5)],
                [Vector2i(2, 3), Vector2i(7, 3), Vector2i(2, 4), Vector2i(7, 4), Vector2i(2, 5), Vector2i(7, 5), Vector2i(2, 6), Vector2i(7, 6), Vector2i(3, 4), Vector2i(6, 4), Vector2i(3, 5), Vector2i(6, 5)],
                [Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(3, 6), Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6), Vector2i(2, 4), Vector2i(7, 4), Vector2i(2, 5), Vector2i(7, 5)],
                [Vector2i(2, 3), Vector2i(7, 3), Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 5), Vector2i(6, 5), Vector2i(2, 6), Vector2i(7, 6)],
                [Vector2i(4, 2), Vector2i(5, 2), Vector2i(2, 4), Vector2i(3, 4), Vector2i(6, 4), Vector2i(7, 4), Vector2i(2, 5), Vector2i(3, 5), Vector2i(6, 5), Vector2i(7, 5), Vector2i(4, 7), Vector2i(5, 7)],
                [Vector2i(2, 3), Vector2i(3, 3), Vector2i(6, 3), Vector2i(7, 3), Vector2i(4, 4), Vector2i(5, 4), Vector2i(4, 5), Vector2i(5, 5), Vector2i(2, 6), Vector2i(3, 6), Vector2i(6, 6), Vector2i(7, 6)],
                [Vector2i(3, 2), Vector2i(6, 2), Vector2i(2, 3), Vector2i(7, 3), Vector2i(2, 4), Vector2i(7, 4), Vector2i(2, 5), Vector2i(7, 5), Vector2i(3, 6), Vector2i(6, 6), Vector2i(3, 7), Vector2i(6, 7)]
            ]
            var formation: Array = formations[int(level / 5) % formations.size()]
            for obstacle in formation:
                if blocker_positions.size() >= obstacle_count:
                    break
                blocker_positions.append(obstacle)
        else:
            for obstacle in _standard_obstacle_formation(level):
                blocker_positions.append(obstacle)
        for obstacle in blocker_positions:
            board[obstacle.y][obstacle.x] = -2
    var board_attempts := 0
    while not _board_has_valid_move() and board_attempts < 100:
        board_attempts += 1
        board.clear()
        for y in range(SIZE):
            var fresh_row: Array = []
            for x in range(SIZE):
                var piece := randi_range(0, TYPES.size() - 1)
                while (x >= 2 and fresh_row[x - 1] == piece and fresh_row[x - 2] == piece) or (y >= 2 and board[y - 1][x] == piece and board[y - 2][x] == piece):
                    piece = randi_range(0, TYPES.size() - 1)
                fresh_row.append(piece)
            board.append(fresh_row)
        for obstacle in blocker_positions:
            board[obstacle.y][obstacle.x] = -2
    # Rare obstacle-heavy layouts can exhaust random retries. Never launch a
    # level with a dead board: rebuild a match-free pattern with a guaranteed
    # legal swap before creating the interactive cells.
    if not _board_has_valid_move():
        if not _force_playable_board():
            push_error("Could not recover a playable Sugar board for level %d." % level)
    _create_board_cells()

func _create_board_cells() -> void:
    # Rebuilding the board must not leave stale buttons behind in the grid.
    cells.clear()
    for old_cell in grid.get_children():
        grid.remove_child(old_cell)
        old_cell.queue_free()
    grid.columns = SIZE
    for y in range(SIZE):
        var button_row: Array = []
        for x in range(SIZE):
            var cell := Button.new()
            # Fit all ten columns inside portrait safe width, including narrow 360px phones.
            # A 30px minimum keeps the 9x9 board compact on narrow portrait devices;
            # keep tiles comfortably tappable while reserving room for panel padding and margins.
            # Tests may construct cells off-tree, so use a conservative compact fallback there.
            var viewport_width := get_viewport_rect().size.x if is_inside_tree() else 360.0
            var cell_size := clampf((viewport_width - 60.0) / SIZE, 30.0, 72.0)
            cell.custom_minimum_size = Vector2(cell_size, cell_size)
            cell.add_theme_font_size_override("font_size", roundi(cell_size * 0.45))
            cell.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
            cell.focus_mode = Control.FOCUS_ALL
            cell.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
            cell.pressed.connect(_on_cell_pressed.bind(x, y))
            grid.add_child(cell)
            button_row.append(cell)
        cells.append(button_row)
    _refresh_board()

func _refresh_board() -> void:
    if cells.is_empty():
        return
    # Reuse one immutable visual style for every tile and state. Creating
    # three StyleBox resources per tile on every tap caused avoidable churn.
    if shared_cell_style == null:
        shared_cell_style = _cell_style()
    for y in range(SIZE):
        for x in range(SIZE):
            var piece: int = board[y][x]
            var cell: Button = cells[y][x]
            cell.scale = Vector2.ONE
            cell.pivot_offset = cell.size / 2.0
            if piece == -2:
                cell.tooltip_text = _sugar_piece_tooltip(-2)
                cell.icon = null
                cell.text = "🪨"
                cell.disabled = true
                cell.modulate = Color.WHITE
                cell.add_theme_color_override("font_color", Color("#B9B9C5"))
                cell.add_theme_stylebox_override("normal", shared_cell_style)
                continue
            cell.disabled = false
            var cell_kind: String = TYPE_NAMES[piece]
            cell.tooltip_text = _sugar_piece_tooltip(piece)
            if specials.has(Vector2i(x, y)):
                var tooltip_special: String = str(specials[Vector2i(x, y)])
                cell.tooltip_text = _sugar_piece_tooltip(piece, tooltip_special)
            cell.text = ""
            cell.icon = SUGAR_TEXTURES[piece]
            cell.expand_icon = true
            if specials.has(Vector2i(x, y)):
                cell.icon = null
                var special_name: String = specials[Vector2i(x, y)]
                if special_name == "rainbow":
                    cell.text = "🌈"
                elif special_name == "striped":
                    cell.text = "⚡"
                elif special_name == "wrapped":
                    cell.text = "💠"
                elif special_name == "fire":
                    cell.text = "🔥"
                elif special_name == "lightning":
                    cell.text = "⚡"
                elif special_name == "crystal_bomb":
                    cell.text = "💣"
                elif special_name == "magic_star":
                    cell.text = "🌟"
            cell.add_theme_color_override("font_color", COLORS[piece])
            cell.add_theme_color_override("font_hover_color", Color.WHITE)
            cell.add_theme_stylebox_override("normal", shared_cell_style)
            cell.add_theme_stylebox_override("hover", shared_cell_style)
            cell.add_theme_stylebox_override("pressed", shared_cell_style)
            cell.modulate = Color("#FFE16A") if selected == Vector2i(x, y) else Color.WHITE
    if score_label:
        score_label.text = "SCORE %d" % score
        moves_label.text = "MOVES %d • %s" % [moves, _moves_pressure_text(moves)]
        moves_label.add_theme_color_override("font_color", _moves_status_color())
        goal_label.text = _level_objective_text()
    if is_instance_valid(objective_progress):
        objective_progress.value = _objective_progress_percent()

func _cell_style() -> StyleBoxFlat:
    # Glossy raised crystal tray with luminous edges and a soft jewel shadow.
    # Individual sugar sprites supply their own highlights; this tray adds depth
    # without expensive per-cell shaders or materials on Android.
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#35245F")
    style.set_corner_radius_all(11)
    style.set_border_width_all(2)
    style.border_color = Color("#71E9FF")
    style.shadow_color = Color("#08031FCC")
    style.shadow_size = 3
    style.shadow_offset = Vector2(0, 2)
    return style

func _on_cell_pressed(x: int, y: int) -> void:
    if not game_active or resolving_turn or moves <= 0 or collected >= target:
        return
    if y < 0 or y >= board.size() or x < 0 or x >= board[y].size():
        return
    var current := Vector2i(x, y)
    if board[y][x] == -2:
        message_label.text = "Stone blocker! Clear Sugar around it."
        return
    if not _is_valid_sugar_cell(current):
        message_label.text = "That space is empty. Choose a glowing Sugar crystal instead."
        return
    if selected.x == -1:
        selected = current
        _refresh_board()
        _animate_selected_cell(current)
        message_label.text = "✨ Sugar selected! Now tap a neighbouring piece."
        return
    if selected == current:
        selected = Vector2i(-1, -1)
        _refresh_board()
        return
    if abs(selected.x - x) + abs(selected.y - y) != 1:
        selected = current
        _refresh_board()
        _animate_selected_cell(current)
        message_label.text = "Choose a piece right beside the glowing Sugar."
        return
    var previous := selected
    selected = Vector2i(-1, -1)
    last_swap_to = current
    _swap(previous, current)
    await _animate_swap_visual(previous, current)
    var matches := _find_matches()
    var activated_special := specials.has(previous) or specials.has(current)
    if matches.is_empty() and not activated_special:
        _swap(previous, current)
        await _animate_swap_visual(previous, current)
        last_swap_to = Vector2i(-1, -1)
        message_label.text = "No match. Try another swap!"
        _react_sparky("oops")
        _refresh_board()
        return
    _play_sfx(SFX_SWAP)
    resolving_turn = true
    moves -= 1
    var forced := {}
    if activated_special:
        forced = _special_combo_forced(previous, current)
    await _resolve_matches(forced)
    resolving_turn = false
    _save_progress()
    _check_game_state()

func _special_combo_forced(a: Vector2i, b: Vector2i) -> Dictionary:
    var forced := {}
    var kind_a: String = specials.get(a, "")
    var kind_b: String = specials.get(b, "")
    if kind_a == "" and kind_b == "":
        return forced
    forced[a] = true
    forced[b] = true

    # Two Rainbow Sugar pieces clear every non-blocked cell.
    if kind_a == "rainbow" and kind_b == "rainbow":
        for y in range(SIZE):
            for x in range(SIZE):
                if board[y][x] >= 0:
                    forced[Vector2i(x, y)] = true
    # Rainbow + any special clears every piece of the partner's colour;
    # any special pieces of that colour then chain-react in the resolver.
    elif kind_a == "rainbow" or kind_b == "rainbow":
        var partner: Vector2i = b if kind_a == "rainbow" else a
        var colour: int = board[partner.y][partner.x]
        for y in range(SIZE):
            for x in range(SIZE):
                if board[y][x] == colour:
                    forced[Vector2i(x, y)] = true
    # Magic Star + Magic Star unleashes a full-board celestial sweep.
    elif kind_a == "magic_star" and kind_b == "magic_star":
        for y in range(SIZE):
            for x in range(SIZE):
                if board[y][x] >= 0:
                    forced[Vector2i(x, y)] = true
    # Crystal Bomb + Crystal Bomb creates two overlapping 7x7 crystal blasts.
    elif kind_a == "crystal_bomb" and kind_b == "crystal_bomb":
        for center in [a, b]:
            for y in range(maxi(0, center.y - 3), mini(SIZE, center.y + 4)):
                for x in range(maxi(0, center.x - 3), mini(SIZE, center.x + 4)):
                    if board[y][x] >= 0:
                        forced[Vector2i(x, y)] = true
    # Wrapped + Wrapped creates two overlapping 5x5 crystal blasts.
    elif kind_a == "wrapped" and kind_b == "wrapped":
        for center in [a, b]:
            for y in range(maxi(0, center.y - 2), mini(SIZE, center.y + 3)):
                for x in range(maxi(0, center.x - 2), mini(SIZE, center.x + 3)):
                    if board[y][x] >= 0:
                        forced[Vector2i(x, y)] = true
    # Fire + Fire launches two expanding 5x5 magical sugar bursts.
    # Respect blockers while the resolver handles adjacent blocker damage.
    elif kind_a == "fire" and kind_b == "fire":
        for center in [a, b]:
            for y in range(maxi(0, center.y - 2), mini(SIZE, center.y + 3)):
                for x in range(maxi(0, center.x - 2), mini(SIZE, center.x + 3)):
                    if board[y][x] >= 0:
                        forced[Vector2i(x, y)] = true
    # Striped + Wrapped clears three rows and three columns around the swap.
    elif (kind_a == "striped" and kind_b == "wrapped") or (kind_a == "wrapped" and kind_b == "striped"):
        var center: Vector2i = a if kind_a == "wrapped" else b
        for offset in range(-1, 2):
            var row := center.y + offset
            var column := center.x + offset
            if row >= 0 and row < SIZE:
                for x in range(SIZE):
                    if board[row][x] >= 0: forced[Vector2i(x, row)] = true
            if column >= 0 and column < SIZE:
                for y in range(SIZE):
                    if board[y][column] >= 0: forced[Vector2i(column, y)] = true
    # Striped + Striped creates a double cross through both pieces.
    elif kind_a == "striped" and kind_b == "striped":
        for center in [a, b]:
            for i in range(SIZE):
                if board[center.y][i] >= 0: forced[Vector2i(i, center.y)] = true
                if board[i][center.x] >= 0: forced[Vector2i(center.x, i)] = true
    # Other pairs still activate both specials; their normal effects chain together.
    return forced

func _animate_gem_idle_wave() -> void:
    # Animate one row at a time: the whole board feels gently alive without
    # creating 81 simultaneous tweens on lower-powered Android phones.
    if not game_active or cells.size() != SIZE:
        return
    var row_index := gem_idle_row % SIZE
    gem_idle_row = (gem_idle_row + 1) % SIZE
    for x in range(SIZE):
        if x >= cells[row_index].size() or board[row_index][x] < 0:
            continue
        var gem: Button = cells[row_index][x]
        if gem.disabled or gem.scale != Vector2.ONE:
            continue
        gem.pivot_offset = gem.size / 2.0
        var idle := create_tween()
        idle.tween_property(gem, "scale", Vector2(1.045, 1.045), 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        idle.tween_property(gem, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _animate_selected_cell(point: Vector2i) -> void:
    if point.y < 0 or point.y >= cells.size() or point.x < 0 or point.x >= cells[point.y].size():
        return
    var cell: Button = cells[point.y][point.x]
    cell.pivot_offset = cell.size / 2.0
    var tween := create_tween()
    tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tween.tween_property(cell, "scale", Vector2(1.12, 1.12), 0.10)
    tween.tween_property(cell, "scale", Vector2.ONE, 0.12)

func _animate_swap_visual(a: Vector2i, b: Vector2i) -> void:
    # Move the actual glossy sugar sprites between their grid positions.
    # GridContainer owns the buttons, so lightweight overlay sprites animate
    # above the board while the underlying cells keep their layout stable.
    if a.y < 0 or a.y >= cells.size() or b.y < 0 or b.y >= cells.size():
        return
    if a.x < 0 or a.x >= cells[a.y].size() or b.x < 0 or b.x >= cells[b.y].size():
        return
    var cell_a: Button = cells[a.y][a.x]
    var cell_b: Button = cells[b.y][b.x]
    if cell_a.icon == null or cell_b.icon == null:
        _refresh_board()
        return
    var rect_a := cell_a.get_global_rect()
    var rect_b := cell_b.get_global_rect()
    var sprite_a := TextureRect.new()
    sprite_a.texture = cell_a.icon
    sprite_a.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    sprite_a.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    sprite_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
    sprite_a.position = (get_global_transform_with_canvas().affine_inverse() * rect_a.position)
    sprite_a.size = rect_a.size
    var sprite_b := TextureRect.new()
    sprite_b.texture = cell_b.icon
    sprite_b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    sprite_b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    sprite_b.mouse_filter = Control.MOUSE_FILTER_IGNORE
    sprite_b.position = (get_global_transform_with_canvas().affine_inverse() * rect_b.position)
    sprite_b.size = rect_b.size
    add_child(sprite_a)
    add_child(sprite_b)
    cell_a.icon = null
    cell_b.icon = null
    var tween := create_tween()
    tween.set_parallel(true)
    tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    tween.tween_property(sprite_a, "position", (get_global_transform_with_canvas().affine_inverse() * rect_b.position), 0.19)
    tween.tween_property(sprite_b, "position", (get_global_transform_with_canvas().affine_inverse() * rect_a.position), 0.19)
    await tween.finished
    sprite_a.queue_free()
    sprite_b.queue_free()
    _refresh_board()

func _swap(a: Vector2i, b: Vector2i) -> void:
    var temp: int = board[a.y][a.x]
    board[a.y][a.x] = board[b.y][b.x]
    board[b.y][b.x] = temp
    var sa = specials.get(a, "")
    var sb = specials.get(b, "")
    specials.erase(a)
    specials.erase(b)
    if sa != "":
        specials[b] = sa
    if sb != "":
        specials[a] = sb

func _booster_unlock_level(booster_name: String) -> int:
    match booster_name:
        "shuffle":
            return 20
        "hammer":
            return 50
        "rainbow":
            return 100
        "nova":
            return 250
        _:
            return 999999


func _booster_progress_text() -> String:
    var lines: Array[String] = []
    var names := ["shuffle", "hammer", "rainbow", "nova"]
    var labels := {"shuffle": "Shuffle", "hammer": "Hammer", "rainbow": "Rainbow Burst", "nova": "Crystal Nova"}
    for booster_name in names:
        var unlock_at := _booster_unlock_level(booster_name)
        if level < unlock_at:
            lines.append("%s unlocks in %d levels (Level %d)" % [labels[booster_name], unlock_at - level, unlock_at])
        elif booster_name == "rainbow" and not rainbow_unlocked:
            lines.append("Rainbow Burst: milestone reached — unlock reward pending")
        elif booster_name == "nova" and not nova_unlocked:
            lines.append("Crystal Nova: milestone reached — unlock reward pending")
        else:
            lines.append("%s ready • %d available" % [labels[booster_name], int(booster_counts.get(booster_name, 0))])
    return "BOOSTER ROADMAP\n" + "\n".join(lines)

func _is_booster_unlocked(booster_name: String, at_level: int = -1) -> bool:
    var checked_level := level if at_level < 0 else at_level
    return checked_level >= _booster_unlock_level(booster_name)

func _level_target_for_level(level_number: int, colour_goal: bool = false) -> int:
    # Scale collection goals to the playable board area so 9x9 levels keep
    # the same challenge density as the original 9x9 tuning.
    var safe_level := maxi(1, level_number)
    var base_target := 0
    if colour_goal:
        base_target = 18 + mini(40, int(sqrt(float(safe_level)) * 0.55))
    else:
        base_target = 30 + mini(50, int(sqrt(float(safe_level)) * 0.8))
    return maxi(1, roundi(float(base_target) * float(SIZE * SIZE) / 100.0))

func _level_cap() -> int:
    if unlocked_level >= 1500:
        return 5000
    if unlocked_level >= 800:
        return 2000
    return 1000

func _moves_status_color() -> Color:
    if moves <= 3:
        return Color("#FF718B")
    if moves <= 7:
        return Color("#FFE16A")
    return Color("#FFF8FF")

func _objective_progress_percent() -> float:
    if target <= 0:
        return 0.0
    return clampf(float(collected) / float(target) * 100.0, 0.0, 100.0)

func _level_objective_text() -> String:
    var boss := ""
    if level % 5 == 0:
        var villains := ["Choco Doom", "Jelly Jinx", "Lord Licorice"]
        boss = "  •  BOSS: " + villains[int(level / 5 - 1) % villains.size()]
    var objective_name := _objective_type_name(target_type)
    return "COLLECT %s  %d / %d%s" % [objective_name, collected, target, boss]

func _find_matches() -> Dictionary:
    var found := {}
    for y in range(SIZE):
        var start := 0
        while start < SIZE:
            var finish := start + 1
            while board[y][start] < 0 and finish < SIZE and board[y][finish] == board[y][start]:
                finish += 1
            while board[y][start] >= 0 and finish < SIZE and board[y][finish] == board[y][start]:
                finish += 1
            if board[y][start] >= 0 and finish - start >= 3:
                for x in range(start, finish):
                    found[Vector2i(x, y)] = true
            start = finish
    for x in range(SIZE):
        var start := 0
        while start < SIZE:
            var finish := start + 1
            while board[start][x] < 0 and finish < SIZE and board[finish][x] == board[start][x]:
                finish += 1
            while board[start][x] >= 0 and finish < SIZE and board[finish][x] == board[start][x]:
                finish += 1
            if board[start][x] >= 0 and finish - start >= 3:
                for y in range(start, finish):
                    found[Vector2i(x, y)] = true
            start = finish
    return found

func _special_kind_for_matches(matches: Dictionary) -> String:
    # Only one contiguous natural line or a true T/L intersection may create
    # a special. Separate simultaneous matches must never be added together
    # to manufacture a stronger special piece.
    var longest_horizontal := 0
    var longest_vertical := 0
    for point_value in matches:
        var point: Vector2i = point_value
        var horizontal := 1
        var cursor: Vector2i = point + Vector2i(-1, 0)
        while matches.has(cursor):
            horizontal += 1
            cursor.x -= 1
        cursor = point + Vector2i(1, 0)
        while matches.has(cursor):
            horizontal += 1
            cursor.x += 1

        var vertical := 1
        cursor = point + Vector2i(0, -1)
        while matches.has(cursor):
            vertical += 1
            cursor.y -= 1
        cursor = point + Vector2i(0, 1)
        while matches.has(cursor):
            vertical += 1
            cursor.y += 1

        longest_horizontal = maxi(longest_horizontal, horizontal)
        longest_vertical = maxi(longest_vertical, vertical)
        if horizontal >= 3 and vertical >= 3:
            return "wrapped"

    var longest_line := maxi(longest_horizontal, longest_vertical)
    if longest_line >= 9:
        return "magic_star"
    if longest_line >= 8:
        return "crystal_bomb"
    if longest_line >= 7:
        return "lightning"
    if longest_line >= 6:
        return "fire"
    if longest_line >= 5:
        return "rainbow"
    if longest_line == 4:
        return "striped"
    return ""

func _match_clear_delay(point: Vector2i, origin: Vector2i) -> float:
    # A tiny distance-based ripple makes clears read as one magical burst,
    # without creating separate tweens or expensive per-tile particles.
    var distance := absi(point.x - origin.x) + absi(point.y - origin.y)
    return minf(float(distance) * 0.012, 0.072)

func _resolve_matches(forced: Dictionary = {}) -> void:
    var chain := 0
    var settle_positions := {}
    var score_before := score
    # Only the player's direct swap may create a new special; cascades must not reuse its old cell.
    var special_creation_point := last_swap_to
    last_swap_to = Vector2i(-1, -1)
    while true:
        var matches := _find_matches()
        var natural_matches: Dictionary = matches.duplicate()
        for forced_point in forced:
            matches[forced_point] = true
        forced.clear()
        if matches.is_empty():
            break
        _play_sfx(SFX_MATCH)
        chain += 1
        # Expand special effects as a queue so specials hit by another blast also activate.
        var clear_set := {}
        var pending: Array = []
        for point in matches:
            pending.append(point)
        while not pending.is_empty():
            var point: Vector2i = pending.pop_back()
            if point.x < 0 or point.x >= SIZE or point.y < 0 or point.y >= SIZE:
                continue
            if clear_set.has(point):
                continue
            clear_set[point] = true
            if not specials.has(point) or board[point.y][point.x] < 0:
                continue
            var kind: String = specials[point]
            if kind == "crystal_bomb" or kind == "fire" or kind == "wrapped":
                _play_magic_blast_sfx()
                _play_magic_blast_visual(point)
                _react_sparky("mega")
            elif kind == "magic_star" or kind == "rainbow":
                _react_sparky("cheer")
            if kind == "striped" or kind == "lightning":
                for i in range(SIZE):
                    pending.append(Vector2i(i, point.y))
                    pending.append(Vector2i(point.x, i))
            elif kind == "wrapped":
                for yy in range(maxi(0, point.y - 1), mini(SIZE, point.y + 2)):
                    for xx in range(maxi(0, point.x - 1), mini(SIZE, point.x + 2)):
                        pending.append(Vector2i(xx, yy))
            elif kind == "rainbow":
                var colour: int = board[point.y][point.x]
                for yy in range(SIZE):
                    for xx in range(SIZE):
                        if board[yy][xx] == colour:
                            pending.append(Vector2i(xx, yy))
            elif kind == "fire" or kind == "crystal_bomb":
                var radius := 2 if kind == "crystal_bomb" else 1
                for yy in range(maxi(0, point.y - radius), mini(SIZE, point.y + radius + 1)):
                    for xx in range(maxi(0, point.x - radius), mini(SIZE, point.x + radius + 1)):
                        pending.append(Vector2i(xx, yy))
            elif kind == "magic_star":
                var colour: int = board[point.y][point.x]
                var second_colour := (colour + 1) % TYPES.size()
                for yy in range(SIZE):
                    for xx in range(SIZE):
                        if board[yy][xx] == colour or board[yy][xx] == second_colour:
                            pending.append(Vector2i(xx, yy))
        var create_kind := _special_kind_for_matches(natural_matches)
        var keep := special_creation_point
        if chain == 1 and create_kind != "" and natural_matches.has(keep):
            clear_set.erase(keep)
            var safe_type := randi_range(0, TYPES.size() - 1)
            for attempt in range(TYPES.size()):
                var has_neighbour := false
                if keep.x > 0 and board[keep.y][keep.x - 1] == safe_type: has_neighbour = true
                if keep.x < SIZE - 1 and board[keep.y][keep.x + 1] == safe_type: has_neighbour = true
                if keep.y > 0 and board[keep.y - 1][keep.x] == safe_type: has_neighbour = true
                if keep.y < SIZE - 1 and board[keep.y + 1][keep.x] == safe_type: has_neighbour = true
                if not has_neighbour: break
                safe_type = (safe_type + 1) % TYPES.size()
            board[keep.y][keep.x] = safe_type
            specials[keep] = create_kind
        # Avoid spawning dozens of simultaneous tweens on mobile GPUs.
        # Resolve the board state in one batch, then redraw the 9x9 grid once.
        # Animate normal match clears with one shared tween. Large special
        # blasts skip per-cell animation to protect mobile frame rate.
        if clear_set.size() <= 18 and cells.size() == SIZE:
            var clear_tween := create_tween()
            clear_tween.set_parallel(true)
            var ripple_origin: Vector2i = special_creation_point if special_creation_point.x >= 0 else clear_set.keys()[0]
            for point in clear_set:
                if point.y >= 0 and point.y < cells.size() and point.x >= 0 and point.x < cells[point.y].size():
                    var matched_cell: Button = cells[point.y][point.x]
                    var ripple_delay := _match_clear_delay(point, ripple_origin)
                    matched_cell.pivot_offset = matched_cell.size / 2.0
                    matched_cell.rotation = 0.0
                    clear_tween.tween_property(matched_cell, "scale", Vector2(0.18, 0.18), 0.13).set_delay(ripple_delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
                    clear_tween.tween_property(matched_cell, "modulate:a", 0.12, 0.13).set_delay(ripple_delay)
                    clear_tween.tween_property(matched_cell, "rotation", 0.10, 0.07).set_delay(ripple_delay)
                    clear_tween.tween_property(matched_cell, "rotation", 0.0, 0.06).set_delay(ripple_delay + 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
            await clear_tween.finished
        else:
            await get_tree().create_timer(0.07).timeout
        var broken_blockers := {}
        for point in clear_set:
            if board[point.y][point.x] >= 0:
                settle_positions[point] = true
            if board[point.y][point.x] == -2:
                broken_blockers[point] = true
                continue
            for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
                var neighbour: Vector2i = point + direction
                if neighbour.x >= 0 and neighbour.x < SIZE and neighbour.y >= 0 and neighbour.y < SIZE and board[neighbour.y][neighbour.x] == -2:
                    broken_blockers[neighbour] = true
        for blocker in broken_blockers:
            board[blocker.y][blocker.x] = -1
            specials.erase(blocker)
        var count := 0
        var objective_count := 0
        for point in clear_set:
            if board[point.y][point.x] >= 0:
                count += 1
                if target_type < 0 or board[point.y][point.x] == target_type:
                    objective_count += 1
                board[point.y][point.x] = -1
                specials.erase(point)
        score += count * 10 * _combo_score_multiplier(chain)
        collected += objective_count
        if count > 0 and not clear_set.is_empty():
            var popup_point: Vector2i = clear_set.keys()[0]
            _spawn_score_popup(count * 10 * chain, popup_point)
        _collapse_columns()
        if collected >= target:
            break
    var points_earned := score - score_before
    if chain > 1:
        _celebrate_combo(chain, points_earned)
    elif points_earned > 0:
        message_label.text = "✨ +%d points! Sweet move, Champion!" % points_earned
    last_swap_to = Vector2i(-1, -1)
    if collected < target and moves > 0:
        _ensure_board_playable()
    _refresh_board()
    # Newly dropped sugar gets a short settle bounce; cap concurrent tweens
    # so cascades remain light on mobile devices.
    if settle_positions.size() <= 18:
        var settle_tween := create_tween()
        settle_tween.set_parallel(true)
        for point in settle_positions:
            if point.y >= 0 and point.y < cells.size() and point.x >= 0 and point.x < cells[point.y].size():
                var dropped_cell: Button = cells[point.y][point.x]
                dropped_cell.pivot_offset = dropped_cell.size / 2.0
                dropped_cell.scale = Vector2(0.78, 0.78)
                settle_tween.tween_property(dropped_cell, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    _animate_special_cells()

func _animate_special_cells() -> void:
    var animated := 0
    var pulse := create_tween()
    pulse.set_parallel(true)
    for point in specials:
        if animated >= 6:
            break
        if point.y < 0 or point.y >= cells.size() or point.x < 0 or point.x >= cells[point.y].size():
            continue
        var special_cell: Button = cells[point.y][point.x]
        special_cell.pivot_offset = special_cell.size / 2.0
        special_cell.scale = Vector2(0.92, 0.92)
        pulse.tween_property(special_cell, "scale", Vector2(1.08, 1.08), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        pulse.tween_property(special_cell, "scale", Vector2.ONE, 0.16).set_delay(0.16)
        animated += 1

func _celebrate_combo(chain: int, points_earned: int) -> void:
    _react_sparky("mega" if chain >= 5 else "cheer")
    message_label.text = _combo_feedback_text(chain, points_earned) + " Sparky cheers!"
    message_label.pivot_offset = message_label.size / 2.0
    var tween := create_tween()
    tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tween.tween_property(message_label, "scale", Vector2(1.12, 1.12), 0.12)
    tween.tween_property(message_label, "scale", Vector2.ONE, 0.16)
    tween.parallel().tween_property(message_label, "modulate", Color("#FFE16A"), 0.12)
    tween.tween_property(message_label, "modulate", Color.WHITE, 0.16)

func _spawn_score_popup(points: int, point: Vector2i) -> void:
    if point.y < 0 or point.y >= cells.size() or point.x < 0 or point.x >= cells[point.y].size():
        return
    var popup := Label.new()
    popup.text = "+%d" % points
    popup.add_theme_font_size_override("font_size", 22)
    popup.add_theme_color_override("font_color", Color("#FFE16A"))
    popup.add_theme_color_override("font_shadow_color", Color("#281747"))
    popup.add_theme_constant_override("shadow_offset_x", 2)
    popup.add_theme_constant_override("shadow_offset_y", 2)
    popup.z_index = 100
    add_child(popup)
    popup.global_position = cells[point.y][point.x].global_position + Vector2(8, 0)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(popup, "position:y", popup.position.y - 42.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
    tween.tween_property(popup, "modulate:a", 0.0, 0.42)
    tween.chain().tween_callback(popup.queue_free)

func _restore_special_pieces(preserved_kinds: Array[String]) -> void:
    if preserved_kinds.is_empty():
        return
    var available_cells: Array[Vector2i] = []
    for y in range(SIZE):
        for x in range(SIZE):
            if board[y][x] >= 0:
                available_cells.append(Vector2i(x, y))
    available_cells.shuffle()
    for index in range(mini(preserved_kinds.size(), available_cells.size())):
        specials[available_cells[index]] = preserved_kinds[index]

func _ensure_board_playable() -> void:
    if _board_has_valid_move():
        return
    var preserved_specials: Array[String] = []
    for position in specials:
        preserved_specials.append(str(specials[position]))
    for attempt in range(200):
        for y in range(SIZE):
            for x in range(SIZE):
                if board[y][x] != -2:
                    board[y][x] = randi_range(0, TYPES.size() - 1)
        specials.clear()
        if _find_matches().is_empty() and _board_has_valid_move():
            _restore_special_pieces(preserved_specials)
            message_label.text = "✨ Sparky refreshed the board — a new move is ready!"
            return
    if _force_playable_board():
        _restore_special_pieces(preserved_specials)
        message_label.text = "✨ Sparky arranged a fresh move for you!"
        return
    message_label.text = "✨ Keep exploring — try a different match!"

func _force_playable_board() -> bool:
    # Start from a match-free repeating pattern, then create a known legal swap.
    for y in range(SIZE):
        for x in range(SIZE):
            if board[y][x] != -2:
                board[y][x] = (x + y * 2) % TYPES.size()
    specials.clear()
    for y in range(SIZE - 1):
        for x in range(SIZE - 2):
            if board[y][x] == -2 or board[y][x + 1] == -2 or board[y][x + 2] == -2 or board[y + 1][x + 2] == -2:
                continue
            var original := [board[y][x], board[y][x + 1], board[y][x + 2], board[y + 1][x + 2]]
            for match_type in range(TYPES.size()):
                for other_type in range(TYPES.size()):
                    if other_type == match_type:
                        continue
                    board[y][x] = match_type
                    board[y][x + 1] = match_type
                    board[y][x + 2] = other_type
                    board[y + 1][x + 2] = match_type
                    if _find_matches().is_empty() and _board_has_valid_move():
                        return true
            board[y][x] = original[0]
            board[y][x + 1] = original[1]
            board[y][x + 2] = original[2]
            board[y + 1][x + 2] = original[3]
    return false

func _collapse_columns() -> void:
    for x in range(SIZE):
        var top := 0
        while top < SIZE:
            if board[top][x] == -2:
                top += 1
                continue
            var bottom := top
            while bottom < SIZE and board[bottom][x] != -2:
                bottom += 1
            var remaining: Array = []
            for y in range(bottom - 1, top - 1, -1):
                if board[y][x] >= 0:
                    remaining.append({"type": board[y][x], "special": specials.get(Vector2i(x, y), "")})
            for y in range(bottom - 1, top - 1, -1):
                var index := bottom - 1 - y
                specials.erase(Vector2i(x, y))
                if index < remaining.size():
                    board[y][x] = remaining[index]["type"]
                    var kind: String = remaining[index]["special"]
                    if kind != "":
                        specials[Vector2i(x, y)] = kind
                else:
                    board[y][x] = randi_range(0, TYPES.size() - 1)
            top = bottom + 1

func _should_show_adaptive_hint() -> bool:
    return failed_attempts >= 10

func _rating_for_remaining_moves(remaining_moves: int) -> int:
    return _level_star_rating(remaining_moves)

func _level_coin_reward(rating: int, score_value: int) -> int:
    return 50 + clampi(rating, 1, 3) * 20 + _score_coin_bonus(score_value)

func _level_reward_preview(level_number: int, rating: int, score_value: int) -> Dictionary:
    var safe_rating := clampi(rating, 1, 3)
    var coin_reward := _level_coin_reward(safe_rating, score_value)
    var gem_reward := maxi(1 if safe_rating == 3 else 0, _boss_victory_gem_reward(level_number, safe_rating))
    return {"coins": coin_reward, "stars": safe_rating, "gems": gem_reward}

func _apply_level_victory() -> int:
    var rating := _rating_for_remaining_moves(moves)
    var preview := _level_reward_preview(level, rating, score)
    last_level_rewards = _add_wallet_rewards(preview["coins"], preview["stars"], preview["gems"])
    # The global cap expands at 800 and 1,500, but never unlocks beyond 5,000.
    unlocked_level = maxi(unlocked_level, _next_level_after_victory(level, unlocked_level))
    if unlocked_level >= 100 and not rainbow_unlocked:
        rainbow_unlocked = true
        booster_counts["rainbow"] += 1
    if unlocked_level >= 250 and not nova_unlocked:
        nova_unlocked = true
        booster_counts["nova"] += 1
    level = unlocked_level
    failed_attempts = 0
    return rating

func _check_game_state() -> void:
    # Ignore duplicate or delayed state checks after a level has already ended.
    if not game_active:
        return
    if collected >= target:
        game_active = false
        session_available = false
        var rating := _apply_level_victory()
        _save_progress()
        _show_result(true, rating)
    elif moves <= 0:
        game_active = false
        session_available = false
        failed_attempts += 1
        _save_progress()
        _show_result(false, 0)
    _refresh_board()

func _show_result(won: bool, rating: int) -> void:
    await _clear_screen()
    var layout := _make_layout()
    var result_avatar := _make_sparky_avatar(Vector2(132, 132), 42)
    layout.add_child(result_avatar)
    _animate_sparky_idle(result_avatar, 0.018)
    _react_sparky("victory" if won else "encourage")
    var result_content := _make_scroll_region(layout)
    if won:
        result_content.add_child(_make_label("🏆 LEVEL COMPLETE!", 32, Color("#FFD86B")))
        result_content.add_child(_make_label("Sparky says: You're a Sugar Champion!", 20, Color("#D9C8FF")))
        result_content.add_child(_make_label("⭐".repeat(rating), 42, Color("#FFE16A")))
        result_content.add_child(_make_label("+%d Gold Coins   +%d Stars   +%d Gems" % [last_level_rewards["coins"], last_level_rewards["stars"], last_level_rewards["gems"]], 19))
        if unlocked_level < _level_cap():
            result_content.add_child(_make_button("NEXT LEVEL  ➜", _start_level, 58))
        else:
            result_content.add_child(_make_label("✨ You've reached the current Sugar Valley frontier!", 18, Color("#72E6A0")))
    else:
        result_content.add_child(_make_label("SO CLOSE, CHAMPION!", 30, Color("#FFD86B")))
        result_content.add_child(_make_label("Sparky: Take a breath. We can do this!", 19, Color("#D9C8FF")))
        result_content.add_child(_make_label(_level_objective_text(), 18))
        if _should_show_adaptive_hint():
            result_content.add_child(_make_label("💡 Sparky's tip: Focus on the lower rows to create cascading matches!", 17, Color("#FFE16A")))
        result_content.add_child(_make_button("TRY AGAIN", func(): _start_selected_level(level), 58))
    layout.add_child(_make_button("SUGAR VALLEY MAP", _show_map))
    layout.add_child(_make_button("HOME", _show_home))

func _is_hint_swap_valid(a: Vector2i, b: Vector2i) -> bool:
    if a.x < 0 or a.x >= SIZE or a.y < 0 or a.y >= SIZE:
        return false
    if b.x < 0 or b.x >= SIZE or b.y < 0 or b.y >= SIZE:
        return false
    if abs(a.x - b.x) + abs(a.y - b.y) != 1:
        return false
    # Hints must never point at holes, blockers, or stale special entries.
    if not _is_valid_sugar_cell(a) or not _is_valid_sugar_cell(b):
        return false
    # Special Sugar can always be activated by an adjacent swap, even when
    # the resulting board has no ordinary three-piece line.
    if specials.has(a) or specials.has(b):
        return true
    _swap(a, b)
    var works := not _find_matches().is_empty()
    _swap(a, b)
    return works

func _hint_swap_priority(a: Vector2i, b: Vector2i) -> int:
    var kind_a: String = str(specials.get(a, ""))
    var kind_b: String = str(specials.get(b, ""))
    if kind_a == "" and kind_b == "":
        return 10
    if kind_a == "" or kind_b == "":
        return 40
    if kind_a == "rainbow" and kind_b == "rainbow":
        return 100
    if kind_a == "magic_star" and kind_b == "magic_star":
        return 95
    if (kind_a == "rainbow" and kind_b == "magic_star") or (kind_b == "rainbow" and kind_a == "magic_star"):
        return 92
    if kind_a == "rainbow" or kind_b == "rainbow":
        return 90
    if kind_a == "wrapped" and kind_b == "wrapped":
        return 80
    if (kind_a == "striped" and kind_b == "wrapped") or (kind_b == "striped" and kind_a == "wrapped"):
        return 75
    if kind_a == "striped" and kind_b == "striped":
        return 70
    return 60

func _best_hint_swap() -> Array[Vector2i]:
    var best: Array[Vector2i] = []
    var best_priority := 0
    var directions: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1)]
    for y in range(SIZE):
        for x in range(SIZE):
            var here := Vector2i(x, y)
            for direction in directions:
                var there: Vector2i = here + direction
                if there.x >= SIZE or there.y >= SIZE:
                    continue
                if not _is_hint_swap_valid(here, there):
                    continue
                var priority := _hint_swap_priority(here, there)
                if priority > best_priority:
                    best_priority = priority
                    best = [here, there]
    return best

func _hint_message_for_swap(hint: Array[Vector2i]) -> String:
    if hint.size() != 2:
        return "No easy match found. Try a shuffle!"
    if specials.has(hint[0]) and specials.has(hint[1]):
        return "✨ Sparky's tip: combine both special Sugar powers for a mega-blast!"
    if specials.has(hint[0]) or specials.has(hint[1]):
        return "💡 Sparky's hint: activate the highlighted special Sugar piece!"
    var a: Vector2i = hint[0]
    var b: Vector2i = hint[1]
    var match_count := 0
    for position in [a, b]:
        var sugar_type: int = board[position.y][position.x]
        for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
            var neighbour: Vector2i = position + direction
            if _is_valid_sugar_cell(neighbour) and board[neighbour.y][neighbour.x] == sugar_type:
                match_count += 1
    if match_count >= 3:
        return "🌟 Sparky says: this swap can set up a bigger match—watch for a cascade!"
    return "💡 Sparky's hint: swap the two glowing Sugar pieces to make a match!"

func _give_hint() -> void:
    if not game_active: return
    var hint := _best_hint_swap()
    if hint.size() == 2:
        _react_sparky("think")
        selected = hint[0]
        message_label.text = _hint_message_for_swap(hint)
        _refresh_board()
        _animate_selected_cell(hint[0])
        _animate_selected_cell(hint[1])
        return
    message_label.text = "No easy match found. Try a shuffle!"

func _board_has_no_start_matches() -> bool:
    return _find_matches().is_empty()

func _board_has_valid_move() -> bool:
    for y in range(SIZE):
        for x in range(SIZE):
            var here := Vector2i(x, y)
            if board[y][x] < 0:
                continue
            for direction in [Vector2i(1, 0), Vector2i(0, 1)]:
                var there: Vector2i = here + direction
                if there.x >= SIZE or there.y >= SIZE:
                    continue
                if board[there.y][there.x] < 0:
                    continue
                _swap(here, there)
                # A special Sugar swap is a legal move even when it creates no
                # ordinary three-in-a-row match; the swap itself activates it.
                var works := specials.has(here) or specials.has(there) or not _find_matches().is_empty()
                _swap(here, there)
                if works:
                    return true
    return false

func _try_shuffle_board() -> bool:
    # Treat shuffling as a transaction: an impossible board layout must not
    # destroy the player's existing board or its special-piece positions.
    # Successful shuffles keep every valid special Sugar piece in circulation.
    var original_board: Array = board.duplicate(true)
    var original_specials: Dictionary = specials.duplicate(true)
    var preserved_special_types: Array[String] = []
    for cell in original_specials:
        var position: Vector2i = cell
        if position.x >= 0 and position.x < SIZE and position.y >= 0 and position.y < SIZE and original_board[position.y][position.x] != -2:
            preserved_special_types.append(str(original_specials[cell]))
    var playable := false
    for attempt in range(200):
        for y in range(SIZE):
            for x in range(SIZE):
                if board[y][x] != -2:
                    board[y][x] = randi_range(0, TYPES.size() - 1)
        specials.clear()
        if _find_matches().is_empty() and _board_has_valid_move():
            playable = true
            break
    if not playable:
        playable = _force_playable_board()
    if not playable:
        board = original_board
        specials = original_specials
        return false
    if not preserved_special_types.is_empty():
        var available_cells: Array[Vector2i] = []
        for y in range(SIZE):
            for x in range(SIZE):
                if board[y][x] >= 0:
                    available_cells.append(Vector2i(x, y))
        available_cells.shuffle()
        for special_index in range(mini(preserved_special_types.size(), available_cells.size())):
            specials[available_cells[special_index]] = preserved_special_types[special_index]
    return true

func _use_shuffle() -> void:
    if not game_active: return
    if not _is_booster_unlocked("shuffle"):
        message_label.text = "Shuffle booster unlocks at Level 20."
        return
    if booster_counts["shuffle"] <= 0:
        message_label.text = "No Shuffle boosters left."
        return
    if not _booster_can_be_used("shuffle", level, int(booster_counts["shuffle"]), true, true, game_active):
        return
    if not _try_shuffle_board():
        message_label.text = "✨ Board refresh failed. Try another move!"
        _refresh_board()
        return
    booster_counts["shuffle"] -= 1
    _play_booster_music()
    _save_progress()
    _refresh_board()
    message_label.text = "✨ Fresh Sugar board! No auto-matches—your next move is ready!"

func _booster_can_be_used(booster_name: String, at_level: int, inventory: int, has_target: bool = true, is_unlocked: bool = true, is_active: bool = true) -> bool:
    # Shared guard for booster actions: fail closed before touching board or inventory.
    if not is_active or not is_unlocked or not _is_booster_unlocked(booster_name, at_level):
        return false
    if inventory <= 0:
        return false
    if booster_name != "shuffle" and not has_target:
        return false
    return true

func _is_valid_sugar_cell(position: Vector2i) -> bool:
    if position.x < 0 or position.x >= SIZE or position.y < 0 or position.y >= board.size():
        return false
    if position.x >= board[position.y].size():
        return false
    return int(board[position.y][position.x]) >= 0

func _use_hammer() -> void:
    if not game_active: return
    if not _is_booster_unlocked("hammer"):
        message_label.text = "Hammer booster unlocks at Level 50."
        return
    if booster_counts["hammer"] <= 0:
        message_label.text = "No Hammer boosters left."
        return
    if not _is_valid_sugar_cell(selected):
        message_label.text = "Select an available Sugar piece first, then tap Hammer."
        return
    if not _booster_can_be_used("hammer", level, int(booster_counts["hammer"]), _is_valid_sugar_cell(selected), true, game_active):
        return
    var target_cell := selected
    booster_counts["hammer"] -= 1
    _play_booster_music()
    _save_progress()
    selected = Vector2i(-1, -1)
    moves -= 1
    if specials.has(target_cell):
        var forced := {target_cell: true}
        await _resolve_matches(forced)
    else:
        var removed_type: int = board[target_cell.y][target_cell.x]
        board[target_cell.y][target_cell.x] = -1
        specials.erase(target_cell)
        if target_type < 0 or removed_type == target_type:
            collected += 1
        score += 30
        for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
            var neighbour: Vector2i = target_cell + direction
            if neighbour.x >= 0 and neighbour.x < SIZE and neighbour.y >= 0 and neighbour.y < SIZE and board[neighbour.y][neighbour.x] == -2:
                board[neighbour.y][neighbour.x] = -1
        _collapse_columns()
        await _resolve_matches()
    message_label.text = "🔨 HAMMER SMASH! Sugar shattered and nearby stone cracked!"
    _refresh_board()
    _check_game_state()


func _use_rainbow_burst() -> void:
    if not game_active: return
    if not rainbow_unlocked or not _is_booster_unlocked("rainbow"):
        message_label.text = "Rainbow Burst unlocks at Level 100."
        return
    if booster_counts["rainbow"] <= 0:
        message_label.text = "No Rainbow Bursts left."
        return
    if not _is_valid_sugar_cell(selected):
        message_label.text = "Select an available Sugar piece first."
        return
    if not _booster_can_be_used("rainbow", level, int(booster_counts["rainbow"]), _is_valid_sugar_cell(selected), rainbow_unlocked, game_active):
        return
    booster_counts["rainbow"] -= 1
    _play_booster_music()
    _save_progress()
    var colour: int = board[selected.y][selected.x]
    var burst_cells := {}
    for y in range(SIZE):
        for x in range(SIZE):
            if board[y][x] == colour:
                burst_cells[Vector2i(x, y)] = true
    selected = Vector2i(-1, -1)
    moves -= 1
    await _resolve_matches(burst_cells)
    message_label.text = "RAINBOW BURST! Specials chain-reacted across the board!"
    _refresh_board()
    _check_game_state()

func _use_crystal_nova() -> void:
    if not game_active: return
    if not nova_unlocked or not _is_booster_unlocked("nova"):
        message_label.text = "Crystal Nova unlocks at Level 250."
        return
    if booster_counts["nova"] <= 0:
        message_label.text = "No Crystal Novas left."
        return
    if not _is_valid_sugar_cell(selected):
        message_label.text = "Select an available Sugar piece first."
        return
    if not _booster_can_be_used("nova", level, int(booster_counts["nova"]), _is_valid_sugar_cell(selected), nova_unlocked, game_active):
        return
    booster_counts["nova"] -= 1
    _play_booster_music()
    _save_progress()
    var nova_cells := {}
    for y in range(maxi(0, selected.y - 1), mini(SIZE, selected.y + 2)):
        for x in range(maxi(0, selected.x - 1), mini(SIZE, selected.x + 2)):
            if board[y][x] >= 0:
                nova_cells[Vector2i(x, y)] = true
    selected = Vector2i(-1, -1)
    moves -= 1
    await _resolve_matches(nova_cells)
    message_label.text = "CRYSTAL NOVA! Nearby Sugar and specials chain-reacted!"
    _refresh_board()
    _check_game_state()

func _local_day_index() -> int:
    var local_date := Time.get_datetime_dict_from_system()
    local_date["hour"] = 0
    local_date["minute"] = 0
    local_date["second"] = 0
    return int(Time.get_unix_time_from_datetime_dict(local_date) / 86400)

func _daily_gem_progress_text(next_streak: int) -> String:
    var safe_streak := clampi(next_streak, 1, 36500)
    if safe_streak % 7 == 0:
        return "💎 BONUS GEM MILESTONE — DAY %d!" % safe_streak
    var days_left := 7 - (safe_streak % 7)
    return "💎 Next bonus Gem in %d consecutive day%s" % [days_left, "" if days_left == 1 else "s"]

func _show_daily_reward() -> void:
    await _clear_screen()
    var layout := _make_layout()
    var today := _local_day_index()
    var reward_status: Dictionary = _daily_reward_status(today)
    var already_claimed := not bool(reward_status.get("claimable", false))
    layout.add_child(_make_label("DAILY SPARK REWARD", 30, Color("#FFD86B")))
    layout.add_child(_make_label("Your login streak: %d days" % daily_streak, 22, Color("#D9C8FF")))
    layout.add_child(_make_label(_daily_streak_status_text(daily_streak), 17, Color("#67E8F9")))
    var preview: Dictionary = reward_status.get("rewards", _daily_reward_preview_for_streak(daily_streak + 1))
    var preview_streak := int(reward_status.get("streak", daily_streak + 1)) if not already_claimed else daily_streak + 1
    layout.add_child(_make_label("Today's gift: +%d Gold Coins, +%d Star, +%d Gem\nBonus Gem every 7 consecutive days (Day 7, 14, 21… )" % [preview["coins"], preview["stars"], preview["gems"]], 19))
    layout.add_child(_make_label(_daily_gem_progress_text(preview_streak), 18, Color("#67E8F9")))
    if today < last_daily_day:
        layout.add_child(_make_label("⚠️ Your device date is earlier than your last reward claim. Check the date to continue.", 18, Color("#FFD86B")))
    elif already_claimed:
        layout.add_child(_make_label("✨ Today's reward is already collected. Come back tomorrow!", 18, Color("#72E6A0")))
    else:
        layout.add_child(_make_button("CLAIM DAILY GIFT 🎁", _claim_daily_reward, 58))
    layout.add_child(_make_button("⌂ HOME", _show_home, 48))

func _daily_reward_streak_for_claim(today: int) -> int:
    # Return -1 when today's reward is already claimed; otherwise calculate
    # the streak that should be recorded for this claim without mutating state.
    # Reject same-day and backwards-clock claims. This prevents a local date
    # rollback from reopening a reward that has already been collected.
    if today <= last_daily_day:
        return -1
    if last_daily_day == today - 1:
        return clampi(daily_streak + 1, 1, 36500)
    return 1

func _daily_reward_coins_for_streak(streak: int) -> int:
    return 100 + clampi(streak, 0, 36500) * 25

func _daily_reward_gem_for_streak(streak: int) -> bool:
    return streak > 0 and streak % 7 == 0


func _daily_reward_preview_for_streak(streak: int) -> Dictionary:
    var safe_streak := clampi(streak, 0, 36500)
    return {"coins": _daily_reward_coins_for_streak(safe_streak), "stars": 1, "gems": 1 if _daily_reward_gem_for_streak(safe_streak) else 0}

func _daily_reward_status(today: int) -> Dictionary:
    var next_streak := _daily_reward_streak_for_claim(today)
    if next_streak < 0:
        return {"claimable": false, "streak": daily_streak, "reason": "claimed"}
    return {"claimable": true, "streak": next_streak, "reason": "ready", "rewards": _daily_reward_preview_for_streak(next_streak)}

func _claim_daily_reward() -> void:
    var today := _local_day_index()
    var next_streak := _daily_reward_streak_for_claim(today)
    if next_streak < 0:
        _show_daily_reward()
        return
    daily_streak = next_streak
    last_daily_day = today
    var reward_coins := _daily_reward_coins_for_streak(daily_streak)
    var reward_gems := 1 if _daily_reward_gem_for_streak(daily_streak) else 0
    var actual_rewards := _add_wallet_rewards(reward_coins, 1, reward_gems)
    _save_progress()
    await _clear_screen()
    var layout := _make_layout()
    layout.add_child(_make_label("DAILY GIFT COLLECTED!", 30, Color("#FFD86B")))
    layout.add_child(_make_label("+%d Gold Coins\n+%d Stars\n+%d Gems" % [actual_rewards["coins"], actual_rewards["stars"], actual_rewards["gems"]], 25, Color("#72E6A0")))
    layout.add_child(_make_label("Sparky: You're building a brilliant streak, Champion!", 18, Color("#D9C8FF")))
    layout.add_child(_make_button("CONTINUE", _show_home, 56))
