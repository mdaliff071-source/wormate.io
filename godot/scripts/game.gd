extends Node2D

const ARENA_RADIUS := 2350.0
const FOOD_COUNT := 260
const BOT_COUNT := 5
const SKINS := [Color("#25d879"), Color("#3299ff"), Color("#ff8a35"), Color("#d65bdf"), Color("#ffd34e"), Color("#36d5dc")]
const FOOD_COLORS := [Color("#ff6b6b"), Color("#ffe66d"), Color("#62e6ff"), Color("#c78bff"), Color("#78f09a")]

var mode := "menu"
var selected_skin := 0
var player_pos := Vector2.ZERO
var player_dir := Vector2.UP
var player_speed := 330.0
var player_radius := 31.0
var player_path: Array[Vector2] = []
var player_length := 13
var bots: Array[Dictionary] = []
var foods: Array[Dictionary] = []
var score := 0
var steering := 0.0
var boost := false
var touch_origin := Vector2.ZERO
var touch_active := false
var camera: Camera2D
var ui: CanvasLayer
var hud: Label
var boost_button: Button
var menu_root: Control

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#091522"))
	_build_ui()
	_show_menu()

func _process(delta: float) -> void:
	if mode != "game":
		return
	var turn := steering
	if abs(turn) < 0.08:
		turn = 0.0
	player_dir = player_dir.rotated(-turn * 2.55 * delta).normalized()
	var speed := player_speed * (1.38 if boost else 1.0)
	player_pos += player_dir * speed * delta
	player_pos = player_pos.limit_length(ARENA_RADIUS - 100.0)
	player_path.push_front(player_pos)
	if player_path.size() > player_length * 9 + 30:
		player_path.resize(player_length * 9 + 30)
	_update_bots(delta)
	_collect_food()
	if is_instance_valid(camera):
		camera.global_position = camera.global_position.lerp(player_pos, 1.0 - exp(-5.0 * delta))
	queue_redraw()
	hud.text = "SCORE  %d     LENGTH  %d     OFFLINE • %d BOTS" % [score, player_length, BOT_COUNT]

func _draw() -> void:
	if mode != "game":
		return
	_draw_arena()
	for f in foods:
		draw_circle(f.p, f.r + 5.0, Color(f.c, 0.16))
		draw_circle(f.p, f.r, f.c)
		draw_circle(f.p + Vector2(-2, -2), f.r * 0.35, Color(1, 1, 1, 0.75))
	for bot in bots:
		_draw_worm(bot.path, bot.color, 27.0, false)
	_draw_worm(player_path, SKINS[selected_skin], player_radius, true)

func _draw_arena() -> void:
	draw_circle(Vector2.ZERO, ARENA_RADIUS, Color("#102b36"))
	for ring in range(1, 8):
		draw_arc(Vector2.ZERO, ARENA_RADIUS * ring / 8.0, 0, TAU, 160, Color(0.25, 0.48, 0.52, 0.15), 2.0)
	for x in range(-2200, 2201, 200):
		for y in range(-2200, 2201, 200):
			if Vector2(x, y).length() < ARENA_RADIUS:
				draw_circle(Vector2(x, y), 2.0, Color(0.35, 0.63, 0.66, 0.18))
	draw_arc(Vector2.ZERO, ARENA_RADIUS, 0, TAU, 220, Color("#4cc6b0"), 13.0)

func _draw_worm(path: Array, color: Color, radius: float, is_player: bool) -> void:
	if path.is_empty():
		return
	var count := mini(path.size(), 120)
	for i in range(count - 1, 0, -1):
		var p: Vector2 = path[i]
		var fade := 1.0 - float(i) / maxf(float(count) * 1.7, 1.0)
		draw_circle(p + Vector2(2, 5), radius * 1.03, Color(0.0, 0.0, 0.0, 0.18 * fade))
		draw_circle(p, radius * (0.96 + 0.04 * fade), color.darkened(float(i) / maxf(float(count), 1.0) * 0.22))
	var head: Vector2 = path[0]
	draw_circle(head, radius + 2, color.lightened(0.12))
	var forward := player_dir if is_player else Vector2.UP
	var side := forward.orthogonal()
	for eye_side: float in [-1.0, 1.0]:
		var eye: Vector2 = head + forward * radius * 0.30 + side * radius * 0.42 * eye_side
		draw_circle(eye, radius * 0.24, Color.WHITE)
		draw_circle(eye + forward * radius * 0.08, radius * 0.12, Color("#14202b"))

func _update_bots(delta: float) -> void:
	for bot in bots:
		var target := _nearest_food(bot.pos)
		var desired: Vector2 = (target - bot.pos).normalized()
		var dir: Vector2 = bot.dir
		var angle := wrapf(desired.angle() - dir.angle(), -PI, PI)
		dir = dir.rotated(clampf(angle, -1.8 * delta, 1.8 * delta)).normalized()
		var pos: Vector2 = bot.pos + dir * float(bot.speed) * delta
		if pos.length() > ARENA_RADIUS - 90.0:
			dir = (-pos).normalized()
			pos = pos.limit_length(ARENA_RADIUS - 90.0)
		bot.pos = pos
		bot.dir = dir
		var path: Array = bot.path
		path.push_front(pos)
		if path.size() > 150:
			path.resize(150)
		bot.path = path

func _nearest_food(from: Vector2) -> Vector2:
	var best := from + Vector2(300, 100)
	var best_d := INF
	for f in foods:
		var d: float = from.distance_squared_to(f.p)
		if d < best_d:
			best_d = d
			best = f.p
	return best

func _collect_food() -> void:
	for i in range(foods.size() - 1, -1, -1):
		if player_pos.distance_to(foods[i].p) < player_radius + foods[i].r + 5:
			foods.remove_at(i)
			score += 10
			player_length += 1
			for j in range(8):
				foods.append(_new_food())
			break

func _new_food() -> Dictionary:
	var angle := randf() * TAU
	var distance := sqrt(randf()) * (ARENA_RADIUS - 120)
	return {"p": Vector2.RIGHT.rotated(angle) * distance, "r": randf_range(7.0, 13.0), "c": FOOD_COLORS[randi() % FOOD_COLORS.size()]}

func _start_game() -> void:
	mode = "game"
	score = 0
	player_length = 13
	player_pos = Vector2.ZERO
	player_dir = Vector2.UP
	player_path.clear()
	for i in range(100):
		player_path.append(player_pos - player_dir * i * 13.0)
	foods.clear()
	bots.clear()
	for i in range(FOOD_COUNT):
		foods.append(_new_food())
	for i in range(BOT_COUNT):
		var a := TAU * float(i) / BOT_COUNT
		var p := Vector2.RIGHT.rotated(a) * 650.0
		var path: Array[Vector2] = []
		for j in range(80):
			path.append(p - Vector2.UP * j * 12.0)
		bots.append({"pos": p, "dir": Vector2.UP, "speed": randf_range(220.0, 280.0), "path": path, "color": SKINS[(i + 1) % SKINS.size()]})
	if is_instance_valid(camera):
		camera.queue_free()
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	add_child(camera)
	camera.make_current()
	menu_root.hide()
	hud.show()
	boost_button.show()
	queue_redraw()

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	menu_root = Control.new()
	menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(menu_root)
	hud = Label.new()
	hud.position = Vector2(25, 18)
	hud.add_theme_font_size_override("font_size", 24)
	hud.add_theme_color_override("font_color", Color.WHITE)
	ui.add_child(hud)
	hud.hide()
	boost_button = Button.new()
	boost_button.text = "BOOST"
	boost_button.size = Vector2(150, 100)
	boost_button.anchor_left = 1.0
	boost_button.anchor_right = 1.0
	boost_button.anchor_top = 1.0
	boost_button.anchor_bottom = 1.0
	boost_button.position = Vector2(-190, -135)
	boost_button.add_theme_font_size_override("font_size", 24)
	boost_button.button_down.connect(func(): boost = true)
	boost_button.button_up.connect(func(): boost = false)
	ui.add_child(boost_button)
	boost_button.hide()

func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-300, -230)
	panel.size = Vector2(600, 460)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#142b3b")
	style.border_color = Color("#3b8e91")
	style.set_border_width_all(3)
	style.set_corner_radius_all(24)
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _show_menu() -> void:
	mode = "menu"
	for child in menu_root.get_children():
		child.queue_free()
	var panel := _panel()
	menu_root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)
	var title := Label.new()
	title.text = "WORM ARENA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 58)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "OFFLINE • SURVIVE • GROW"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 22)
	box.add_child(sub)
	var play := Button.new()
	play.text = "PLAY"
	play.custom_minimum_size = Vector2(280, 76)
	play.add_theme_font_size_override("font_size", 32)
	play.pressed.connect(_show_skin_select)
	box.add_child(play)

func _show_skin_select() -> void:
	for child in menu_root.get_children():
		child.queue_free()
	var panel := _panel()
	menu_root.add_child(panel)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)
	var title := Label.new()
	title.text = "CHOOSE YOUR SKIN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	box.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	for i in range(SKINS.size()):
		var b := Button.new()
		b.text = "SKIN %d%s" % [i + 1, " ✓" if selected_skin == i else ""]
		b.custom_minimum_size = Vector2(145, 62)
		b.modulate = SKINS[i]
		b.pressed.connect(func(index: int = i): selected_skin = index; _show_skin_select())
		grid.add_child(b)
	var play := Button.new()
	play.text = "PLAY OFFLINE"
	play.custom_minimum_size = Vector2(280, 70)
	play.add_theme_font_size_override("font_size", 28)
	play.pressed.connect(_start_game)
	box.add_child(play)
	var back := Button.new()
	back.text = "BACK"
	back.pressed.connect(_show_menu)
	box.add_child(back)

func _input(event: InputEvent) -> void:
	if mode != "game":
		return
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < get_viewport_rect().size.x * 0.58:
			touch_active = true
			touch_origin = event.position
		elif not event.pressed:
			touch_active = false
			steering = 0.0
	elif event is InputEventScreenDrag and touch_active:
		steering = clampf((event.position.x - touch_origin.x) / 180.0, -1.0, 1.0)
	elif event is InputEventMouseButton:
		if event.pressed and event.position.x < get_viewport_rect().size.x * 0.58:
			touch_active = true
			touch_origin = event.position
		else:
			touch_active = false
			steering = 0.0
	elif event is InputEventMouseMotion and touch_active:
		steering = clampf((event.position.x - touch_origin.x) / 180.0, -1.0, 1.0)
