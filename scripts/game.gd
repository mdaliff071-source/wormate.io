extends Node2D

const WORLD_SIZE = Vector2(2600, 1800)
const FOOD_COUNT = 170
const BOT_COUNT = 5

var rng = RandomNumberGenerator.new()
var mode = "menu"
var skin_index = 0
var skins = [Color("#25df7b"), Color("#27a4ff"), Color("#ff8a28"), Color("#d85bff"), Color("#ffd23f"), Color("#26d7d1")]
var player = {}
var bots = []
var foods = []
var touch_point = Vector2()
var touch_active = false
var boost = false
var camera_pos = Vector2()
var world_time = 0.0
var score = 0
var font = null
var sheet = null
var food_textures = []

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
	player = {"pos": WORLD_SIZE * 0.5, "angle": 0.0, "speed": 205.0, "body": [], "color": skins[skin_index], "length": 12}
	for i in range(24):
		player.body.append(player.pos + Vector2(-i * 13.0, 0))
	score = 0
	bots.clear()
	for i in range(BOT_COUNT):
		var p = Vector2(rng.randf_range(250, WORLD_SIZE.x - 250), rng.randf_range(250, WORLD_SIZE.y - 250))
		var body = []
		for j in range(15):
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
		for bot in bots:
			_update_worm(bot, delta, false)
		_collect_food()
		camera_pos = camera_pos.linear_interpolate(player.pos, min(1.0, delta * 5.0))
	update()

func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			touch_active = true
			touch_point = event.position
			if mode == "menu":
				_menu_tap(event.position)
			elif event.position.x > get_viewport_rect().size.x * 0.78 and event.position.y > get_viewport_rect().size.y * 0.62:
				boost = true
		else:
			touch_active = false
			boost = false
	elif event is InputEventScreenDrag:
		touch_point = event.position
	elif event is InputEventMouseButton and event.pressed:
		if mode == "menu":
			_menu_tap(event.position)
		else:
			touch_point = event.position
			touch_active = true
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(BUTTON_LEFT):
		touch_point = event.position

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
		var screen_center = get_viewport_rect().size * 0.5
		var aim = touch_point - screen_center
		if touch_active and aim.length() > 25:
			target_angle = aim.angle()
	else:
		w.turn += delta
		if rng.randf() < delta * 0.8:
			w.angle += rng.randf_range(-0.75, 0.75)
		target_angle = w.angle
	var diff = wrapf(target_angle - w.angle, -PI, PI)
	w.angle += clamp(diff, -delta * 2.7, delta * 2.7)
	var speed = w.speed if is_player else 145.0
	if is_player and boost:
		speed *= 1.45
	w.pos += Vector2(cos(w.angle), sin(w.angle)) * speed * delta
	w.pos.x = clamp(w.pos.x, 30, WORLD_SIZE.x - 30)
	w.pos.y = clamp(w.pos.y, 30, WORLD_SIZE.y - 30)
	w.body.push_front(w.pos)
	var spacing = 12.0
	while w.body.size() > 2 and w.body[1].distance_to(w.body[0]) < spacing:
		w.body.remove(1)
	while w.body.size() > w.length + 14:
		w.body.pop_back()

func _collect_food():
	for i in range(foods.size() - 1, -1, -1):
		if player.pos.distance_to(foods[i].pos) < 34:
			foods.remove(i)
			player.length += 1
			score += 10
			var p = Vector2(rng.randf_range(45, WORLD_SIZE.x - 45), rng.randf_range(45, WORLD_SIZE.y - 45))
			foods.append({"pos": p, "color": Color.from_hsv(rng.randf(), 0.72, 1.0), "size": rng.randf_range(7, 12), "art": rng.randi_range(0, 11)})

func _draw():
	var screen = get_viewport_rect().size
	if mode == "menu":
		_draw_menu(screen)
	else:
		draw_set_transform(screen * 0.5 - camera_pos, 0, Vector2.ONE)
		_draw_world()
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		_draw_hud(screen)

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
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("#102b35"))
	for x in range(0, int(WORLD_SIZE.x), 100):
		draw_line(Vector2(x, 0), Vector2(x, WORLD_SIZE.y), Color(0.25, 0.5, 0.55, 0.13), 1)
	for y in range(0, int(WORLD_SIZE.y), 100):
		draw_line(Vector2(0, y), Vector2(WORLD_SIZE.x, y), Color(0.25, 0.5, 0.55, 0.13), 1)
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color("#4ee0c0"), false, 8)
	for f in foods:
		draw_circle(f.pos, f.size + 4, Color(f.color.r, f.color.g, f.color.b, 0.18))
		draw_circle(f.pos, f.size, f.color)
		draw_circle(f.pos + Vector2(-2, -2), f.size * 0.32, Color(1, 1, 1, 0.8))
	for bot in bots:
		_draw_worm(bot)
	_draw_worm(player)

func _draw_worm(w):
	for i in range(w.body.size() - 1, -1, -1):
		var p = w.body[i]
		var radius = 18.0 if i == 0 else 15.0
		draw_circle(p + Vector2(2, 4), radius + 2, Color(0, 0, 0, 0.20))
		draw_circle(p, radius, w.color.darkened(min(0.32, i * 0.006)))
	var head = w.body[0]
	var forward = Vector2(cos(w.angle), sin(w.angle))
	var side = Vector2(-forward.y, forward.x)
	var points = PoolVector2Array([head + forward * 24, head + forward * 7 + side * 19, head - forward * 15 + side * 15, head - forward * 19 - side * 15, head + forward * 7 - side * 19])
	draw_colored_polygon(points, w.color.lightened(0.10))
	draw_circle(head + forward * 9 + side * 7, 4, Color.white)
	draw_circle(head + forward * 9 - side * 7, 4, Color.white)
	draw_circle(head + forward * 11 + side * 7, 2, Color("#14232c"))
	draw_circle(head + forward * 11 - side * 7, 2, Color("#14232c"))

func _draw_hud(size):
	draw_rect(Rect2(12, 12, 190, 44), Color(0, 0, 0, 0.42))
	draw_string(get_font(), Vector2(24, 42), "SCORE  " + str(score), Color.white)
	draw_rect(Rect2(size.x - 115, size.y - 100, 96, 78), Color(0.1, 0.65, 0.9, 0.7))
	draw_string(get_font(), Vector2(size.x - 97, size.y - 54), "BOOST", Color.white)
	draw_string(get_font(), Vector2(18, size.y - 22), "Drag to steer", Color("#d8f4ff"))

func get_font():
	return font
