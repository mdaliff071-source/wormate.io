extends Node2D

const WORLD_SIZE = Vector2(2600, 1800)
const FOOD_COUNT = 65
const BOT_COUNT = 2
const MAX_LENGTH = 80
const MAX_FOODS = 180

var rng = RandomNumberGenerator.new()
var mode = "menu"
var skin_index = 0
var skins = [Color("#25df7b"), Color("#27a4ff"), Color("#ff8a28"), Color("#d85bff"), Color("#ffd23f"), Color("#26d7d1")]
var player = {}
var bots = []
var foods = []
var touch_point = Vector2()
var touch_active = false
var joystick_active = false
var joystick_touch_id = -1
var boost_touch_id = -1
var joystick_center = Vector2(100, 500)
var joystick_vector = Vector2.ZERO
var joystick_radius = 58.0
var boost = false
var camera_pos = Vector2()
var world_time = 0.0
var score = 0
var font = null
var sheet = null
var food_textures = []
var death_reason = ""

func _ready():
	rng.randomize()
	OS.window_fullscreen = true
	var font_owner = Control.new()
	font_owner.name = "FontSource"
	add_child(font_owner)
	font = font_owner.get_font("font")
	_load_art()
	_reset_player()
	set_process(true)
	set_process_input(true)

func _load_art():
	var path = "res://Assets/Resources/GameArt/sprite_sheet.png"
	if ResourceLoader.exists(path):
		sheet = load(path)
		if sheet:
			for i in range(12):
				var atlas = AtlasTexture.new()
				atlas.atlas = sheet
				var cell_w = sheet.get_width() / 4
				var cell_h = sheet.get_height() / 4
				var row = int(i / 4) + 1
				var col = i % 4
				atlas.region = Rect2(col * cell_w, row * cell_h, cell_w, cell_h)
				food_textures.append(atlas)

func _reset_player():
	player = {"pos": WORLD_SIZE * 0.5, "angle": 0.0, "speed": 205.0, "body": [], "color": skins[skin_index], "length": 14}
	for i in range(14):
		player.body.append(player.pos + Vector2(-i * 12.0, 0))
	score = 0
	bots.clear()
	for i in range(BOT_COUNT):
		var p = Vector2(rng.randf_range(250, WORLD_SIZE.x - 250), rng.randf_range(250, WORLD_SIZE.y - 250))
		var body = []
		for j in range(16):
			body.append(p + Vector2(-j * 12, 0))
		bots.append({"pos": p, "angle": rng.randf_range(-PI, PI), "body": body, "color": skins[(i + 1) % skins.size()], "turn": 0.0})
	foods.clear()
	for i in range(FOOD_COUNT):
		foods.append({"pos": Vector2(rng.randf_range(45, WORLD_SIZE.x - 45), rng.randf_range(45, WORLD_SIZE.y - 45)), "color": Color.from_hsv(rng.randf(), 0.72, 1.0), "size": rng.randf_range(7, 12), "art": rng.randi_range(0, 11)})
	camera_pos = player.pos

func _process(delta):
	world_time += delta
	if mode == "game":
		_update_worm(player, delta, true)
		for i in range(bots.size() - 1, -1, -1):
			_update_worm(bots[i], delta, false)
		_collect_food()
		_check_collisions()
		camera_pos = camera_pos.linear_interpolate(player.pos, min(1.0, delta * 5.0))
	update()

func _input(event):
	if event is InputEventScreenTouch:
		var tid = event.index
		if event.pressed:
			if mode == "menu":
				_menu_tap(event.position)
			elif mode == "dead":
				_reset_player()
				mode = "game"
			elif event.position.x < get_viewport_rect().size.x * 0.48 and event.position.y > get_viewport_rect().size.y * 0.48 and joystick_touch_id == -1:
				joystick_touch_id = tid
				joystick_active = true
				joystick_center = event.position
				joystick_vector = Vector2.ZERO
			elif event.position.x > get_viewport_rect().size.x * 0.70 and event.position.y > get_viewport_rect().size.y * 0.58 and boost_touch_id == -1:
				boost_touch_id = tid
				boost = true
		else:
			if tid == joystick_touch_id:
				joystick_touch_id = -1
				joystick_active = false
				joystick_vector = Vector2.ZERO
			if tid == boost_touch_id:
				boost_touch_id = -1
				boost = false
	elif event is InputEventScreenDrag:
		if event.index == joystick_touch_id:
			joystick_vector = (event.position - joystick_center).clamped(joystick_radius) / joystick_radius
	elif event is InputEventMouseButton:
		if event.pressed:
			if mode == "menu":
				_menu_tap(event.position)
			elif mode == "dead":
				_reset_player()
				mode = "game"
			elif event.position.x > get_viewport_rect().size.x * 0.70 and event.position.y > get_viewport_rect().size.y * 0.58:
				boost = true
			else:
				joystick_touch_id = 0
				joystick_active = true
				joystick_center = event.position
		else:
			joystick_touch_id = -1
			joystick_active = false
			joystick_vector = Vector2.ZERO
			boost = false
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(BUTTON_LEFT):
		if joystick_active:
			joystick_vector = (event.position - joystick_center).clamped(joystick_radius) / joystick_radius

func _menu_tap(p):
	var size = get_viewport_rect().size
	if p.y > size.y * 0.48 and p.y < size.y * 0.66:
		if p.x < size.x * 0.5:
			skin_index = (skin_index + skins.size() - 1) % skins.size()
		else:
			skin_index = (skin_index + 1) % skins.size()
	elif p.y > size.y * 0.70:
		_reset_player()
		mode = "game"

func _update_worm(w, delta, is_player):
	var target_angle = w.angle
	if is_player:
		if joystick_vector.length() > 0.18:
			target_angle = joystick_vector.angle()
	else:
		w.turn += delta
		if rng.randf() < delta * 0.8:
			w.angle += rng.randf_range(-0.75, 0.75)
		target_angle = w.angle
	var diff = wrapf(target_angle - w.angle, -PI, PI)
	w.angle += clamp(diff, -delta * 4.4, delta * 4.4)
	var speed = w.speed if is_player else 145.0
	if is_player and boost:
		speed *= 1.45
	w.pos += Vector2(cos(w.angle), sin(w.angle)) * speed * delta
	w.pos.x = clamp(w.pos.x, 30, WORLD_SIZE.x - 30)
	w.pos.y = clamp(w.pos.y, 30, WORLD_SIZE.y - 30)
	if w.body.empty() or w.body[0].distance_to(w.pos) >= 12.0:
		w.body.push_front(w.pos)
	var wanted = clamp(int(w.length) + 2, 12, MAX_LENGTH + 2)
	while w.body.size() > wanted:
		w.body.pop_back()

func _collect_food():
	for i in range(foods.size() - 1, -1, -1):
		if player.pos.distance_to(foods[i].pos) < 34:
			foods.remove(i)
			player.length = min(MAX_LENGTH, player.length + 1)
			score += 10
			var p = Vector2(rng.randf_range(45, WORLD_SIZE.x - 45), rng.randf_range(45, WORLD_SIZE.y - 45))
			_spawn_food(p)

func _draw():
	var screen = get_viewport_rect().size
	if mode == "menu":
		_draw_menu(screen)
	else:
		draw_rect(Rect2(Vector2.ZERO, screen), Color("#07111e"))
		draw_set_transform(screen * 0.5 - camera_pos, 0, Vector2.ONE)
		_draw_world()
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		_draw_hud(screen)
		if mode == "dead":
			draw_rect(Rect2(Vector2.ZERO, screen), Color(0.01, 0.03, 0.06, 0.72))
			draw_string(get_font(), Vector2(screen.x * 0.5 - 75, screen.y * 0.46), "WORM LOST", Color("#ff6677"))
			draw_string(get_font(), Vector2(screen.x * 0.5 - 105, screen.y * 0.55), "Tap to respawn", Color.white)

func _draw_menu(size):
	draw_rect(Rect2(Vector2.ZERO, size), Color("#102331"))
	for i in range(18):
		var x = fmod(i * 127.0 + world_time * 12.0, size.x)
		draw_circle(Vector2(x, fmod(i * 61.0, size.y)), 2, Color(0.3, 0.7, 0.8, 0.25))
	draw_string(get_font(), Vector2(size.x * 0.5 - 170, size.y * 0.24), "WORM ARENA", Color("#f4fbff"))
	draw_string(get_font(), Vector2(size.x * 0.5 - 86, size.y * 0.37), "CHOOSE SKIN", Color("#9bb5c4"))
	draw_circle(Vector2(size.x * 0.5, size.y * 0.53), 35, skins[skin_index])
	draw_string(get_font(), Vector2(size.x * 0.5 - 145, size.y * 0.55), "<     >    CHANGE", Color("#ffffff"))
	draw_rect(Rect2(size.x * 0.5 - 110, size.y * 0.70, 220, 62), Color("#20bd78"))
	draw_string(get_font(), Vector2(size.x * 0.5 - 43, size.y * 0.70 + 40), "PLAY", Color("#ffffff"))

func _draw_world():
	# Arena floor and outer space.
	draw_rect(Rect2(Vector2(-600, -600), WORLD_SIZE + Vector2(1200, 1200)), Color("#081522"))
	for i in range(12):
		var sx = fmod(i * 173.0 + i * 19.0, WORLD_SIZE.x + 900.0) - 450.0
		var sy = fmod(i * 97.0 + i * 43.0, WORLD_SIZE.y + 900.0) - 450.0
		draw_circle(Vector2(sx, sy), 1.5, Color(0.42, 0.72, 0.9, 0.22))
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("#102b40"))
	for x in range(0, int(WORLD_SIZE.x), 160):
		draw_line(Vector2(x, 0), Vector2(x, WORLD_SIZE.y), Color(0.25, 0.62, 0.78, 0.10), 1)
	for y in range(0, int(WORLD_SIZE.y), 160):
		draw_line(Vector2(0, y), Vector2(WORLD_SIZE.x, y), Color(0.25, 0.62, 0.78, 0.10), 1)
	draw_rect(Rect2(Vector2(-10, -10), WORLD_SIZE + Vector2(20, 20)), Color("#19d9c0"), false, 18)
	draw_rect(Rect2(Vector2(8, 8), WORLD_SIZE - Vector2(16, 16)), Color(0.12, 0.55, 0.67, 0.45), false, 2)
	for f in foods:
		draw_circle(f.pos, f.size, f.color)
		draw_circle(f.pos + Vector2(-2, -2), f.size * 0.30, Color(1, 1, 1, 0.85))
	for bot in bots:
		_draw_worm(bot)
	_draw_worm(player)

func _draw_worm(w):
	if w.body.size() < 2:
		return
	var pts = PoolVector2Array()
	for p in w.body:
		pts.append(p + Vector2(2, 4))
	draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.20), 31.0, true)
	var body_points = PoolVector2Array(w.body)
	draw_polyline(body_points, w.color.darkened(0.18), 27.0, true)
	draw_polyline(body_points, w.color, 23.0, true)
	var head = w.body[0]
	var forward = Vector2(cos(w.angle), sin(w.angle))
	var side = Vector2(-forward.y, forward.x)
	var points = PoolVector2Array([head + forward * 23, head + forward * 9 + side * 18, head - forward * 15 + side * 16, head - forward * 19 - side * 16, head + forward * 9 - side * 18])
	draw_colored_polygon(points, w.color.lightened(0.16))
	draw_polyline(PoolVector2Array([points[0], points[1], points[2], points[3], points[4], points[0]]), w.color.darkened(0.30), 2.0, true)
	draw_circle(head + forward * 9 + side * 7, 4.5, Color.white)
	draw_circle(head + forward * 9 - side * 7, 4.5, Color.white)
	draw_circle(head + forward * 11 + side * 7, 2.2, Color("#14232c"))
	draw_circle(head + forward * 11 - side * 7, 2.2, Color("#14232c"))

func _draw_hud(size):
	draw_rect(Rect2(12, 12, 250, 48), Color(0.01, 0.06, 0.10, 0.72))
	draw_rect(Rect2(12, 12, 250, 48), Color(0.16, 0.85, 0.78, 0.7), false, 2)
	draw_string(get_font(), Vector2(26, 43), "SCORE " + str(score) + "  LENGTH " + str(player.length), Color.white)
	var jc = Vector2(94, size.y - 112)
	if joystick_active:
		jc = joystick_center
	draw_circle(jc, joystick_radius, Color(0.12, 0.45, 0.58, 0.30))
	draw_arc(jc, joystick_radius, 0.0, TAU, 32, Color(0.35, 0.85, 0.95, 0.72), 3.0, true)
	draw_circle(jc + joystick_vector * 35.0, 23.0, Color(0.55, 0.90, 1.0, 0.88))
	# Circular touch-control button, not a rectangular panel.
	var bc = Vector2(size.x - 76, size.y - 112)
	draw_circle(bc, 48.0, Color(0.05, 0.38, 0.62, 0.38))
	draw_arc(bc, 48.0, 0.0, TAU, 36, Color(0.35, 0.82, 1.0, 0.9), 4.0, true)
	draw_circle(bc, 35.0, Color(0.10, 0.62, 0.88, 0.78) if boost else Color(0.12, 0.42, 0.62, 0.72))
	draw_string(get_font(), Vector2(bc.x - 28, bc.y + 5), "BOOST", Color.white)
	draw_string(get_font(), Vector2(18, size.y - 22), "JOYSTICK: MOVE", Color("#d8f4ff"))

func get_font():
	return font

func _spawn_food(p):
	if foods.size() >= MAX_FOODS:
		return
	foods.append({"pos": p, "color": Color.from_hsv(rng.randf(), 0.72, 1.0), "size": rng.randf_range(7, 11), "art": 0})

func _check_collisions():
	# Player head checks every segment of every bot, including the tail.
	for bot in bots:
		if _head_hits_body(player, bot):
			death_reason = "Head hit worm body"
			_drop_worm_food(player)
			mode = "dead"
			boost = false
			joystick_active = false
			joystick_vector = Vector2.ZERO
			return
	# Bot heads also check the player's complete body and other bots.
	for i in range(bots.size() - 1, -1, -1):
		var bot = bots[i]
		var died = _head_hits_body(bot, player)
		if not died:
			for j in range(bots.size()):
				if i != j and _head_hits_body(bot, bots[j]):
					died = true
					break
		if died:
			_drop_worm_food(bot)
			bots.remove(i)
			_spawn_bot()

func _head_hits_body(mover, target):
	if target.body.size() < 2:
		return false
	for j in range(1, target.body.size()):
		if mover.pos.distance_squared_to(target.body[j]) < 625.0:
			return true
	return false

func _drop_worm_food(w):
	# Reserve room first so death drops are not silently rejected at the food cap.
	var count = int(ceil(min(w.body.size(), 60) / 2.0))
	while foods.size() + count > MAX_FOODS and foods.size() > 0:
		foods.remove(0)
	for i in range(0, min(w.body.size(), 60), 2):
		foods.append({"pos": w.body[i], "color": w.color.lightened(0.12), "size": 10.0, "art": 0})

func _spawn_bot():
	var p = Vector2(rng.randf_range(250, WORLD_SIZE.x - 250), rng.randf_range(250, WORLD_SIZE.y - 250))
	var body = []
	for j in range(16):
		body.append(p + Vector2(-j * 12, 0))
	bots.append({"pos": p, "angle": rng.randf_range(-PI, PI), "body": body, "color": skins[rng.randi_range(0, skins.size() - 1)], "turn": 0.0})
