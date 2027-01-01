extends Node2D

var world_size = Vector2(30000, 30000)
var room_boost_multiplier = 1.45
var room_food_rate = 1.0
var room_config = {}
const FOOD_COUNT = 220
const MAX_FOODS = 500

var rng = RandomNumberGenerator.new()
var mode = "menu"
var skin_index = 0
var head_index = 0
var body_index = 0
var head_textures = []
var body_textures = []
var skins = [Color("#25df7b"), Color("#27a4ff"), Color("#ff8a28"), Color("#d85bff"), Color("#ffd23f"), Color("#26d7d1")]
var player = {}
var powerups = []
var food_eaten = 0
var boost_multiplier = 1.0
var score_multiplier = 1
var boost_time_left = 0.0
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
var camera_zoom = 1.0
var world_time = 0.0
var score = 0
var font = null
var sheet = null
var food_textures = []
var death_reason = ""
const SERVER_BASE_URL = "wss://wormate-controller.mdaliff071.workers.dev"
var selected_region = "asia"
var ws = null
var ws_status = "SERVER NOT DEPLOYED"
var network_ready = false
var network_retry_rect = Rect2()
var ws_join_sent = false
var ws_text_mode_set = false
var ws_send_timer = 0.0
var ws_reconnect_timer = 0.0
const WS_RECONNECT_DELAY = 3.0
var remote_players = {}
var remote_render = {}
var player_name_input = null
var bots = []
const MAX_BOTS = 50
var bot_names = ["Nova", "Pixel", "Comet", "Turbo", "Mango", "Blaze", "Orbit", "Frost", "Spark", "Rex"]

func _ready():
	rng.randomize()
	OS.window_fullscreen = true
	var font_owner = Control.new()
	font_owner.name = "FontSource"
	add_child(font_owner)
	font = font_owner.get_font("font")
	_load_art()
	player_name_input = LineEdit.new()
	player_name_input.name = "PlayerName"
	player_name_input.placeholder_text = "Enter your name"
	player_name_input.text = "Player"
	player_name_input.max_length = 16
	player_name_input.rect_position = Vector2(300, 140)
	player_name_input.rect_size = Vector2(360, 42)
	player_name_input.show_on_touch = true
	add_child(player_name_input)
	ws = WebSocketClient.new()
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
	var head_dir = Directory.new()
	if head_dir.open("res://Assets/Resources/GameArt/heads") == OK:
		head_dir.list_dir_begin(true, true)
		var head_file = head_dir.get_next()
		while head_file != "":
			if not head_dir.current_is_dir() and head_file.to_lower().ends_with(".png"):
				head_textures.append(load("res://Assets/Resources/GameArt/heads/" + head_file))
			head_file = head_dir.get_next()
		head_dir.list_dir_end()
	var body_dir = Directory.new()
	if body_dir.open("res://Assets/Resources/GameArt/body") == OK:
		body_dir.list_dir_begin(true, true)
		var body_file = body_dir.get_next()
		while body_file != "":
			if not body_dir.current_is_dir() and body_file.to_lower().ends_with(".png"):
				body_textures.append(load("res://Assets/Resources/GameArt/body/" + body_file))
			body_file = body_dir.get_next()
		body_dir.list_dir_end()
	head_textures.sort_custom(self, "_texture_name_less")
	body_textures.sort_custom(self, "_texture_name_less")

func _texture_name_less(a, b):
	return a.resource_path < b.resource_path

func _reset_player(preserve_food = false):
	player = {"pos": world_size * 0.5, "angle": 0.0, "speed": float(room_config.get("speed", 205.0)), "body": [], "color": skins[skin_index], "length": 14}
	for i in range(14):
		player.body.append(player.pos + Vector2(-i * 12.0, 0))
	score = 0
	food_eaten = 0
	boost_multiplier = 1.0
	score_multiplier = 1
	boost_time_left = 0.0
	if not preserve_food:
		foods.clear()
	powerups.clear()
	for i in range(FOOD_COUNT):
		foods.append({"pos": _random_world_position(45.0), "color": Color.from_hsv(rng.randf(), 0.72, 1.0), "size": rng.randf_range(1.8, 2.6), "art": rng.randi_range(0, 11)})
	for i in range(7):
		_spawn_powerup()
	_sync_bots(int(room_config.get("botCount", 10)))
	camera_pos = player.pos
	camera_zoom = 1.0

func _process(delta):
	world_time += delta
	_network_poll(delta)
	_update_remote_smoothing(delta)
	if mode == "game" and network_ready:
		_update_worm(player, delta, true)
		_update_bots(delta)
		_check_collisions()
		if mode == "game":
			_collect_bot_food()
			if boost_time_left > 0.0:
				boost_time_left = max(0.0, boost_time_left - delta)
				if boost_time_left == 0.0:
					boost_multiplier = 1.0
					score_multiplier = 1
			_collect_food()
			_collect_powerups()
		camera_pos = camera_pos.linear_interpolate(player.pos, min(1.0, delta * 5.0))
		var target_zoom = clamp(1.0 / (1.0 + max(0.0, float(player.length) - 14.0) * 0.006), 0.62, 1.0)
		camera_zoom = lerp(camera_zoom, target_zoom, min(1.0, delta * 2.5))
	update()

func _input(event):
	if event is InputEventScreenTouch:
		var tid = event.index
		if event.pressed:
			if mode == "menu":
				_menu_tap(event.position)
			elif mode == "dead":
				_start_game()
			elif mode == "game" and not network_ready:
				if network_retry_rect.has_point(event.position):
					_connect_network()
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
				_start_game()
			elif mode == "game" and not network_ready:
				if network_retry_rect.has_point(event.position):
					_connect_network()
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

func _get_player_name():
	if player_name_input == null:
		return "Player"
	var value = player_name_input.text.strip_edges()
	return value.substr(0, 16) if value != "" else "Player"

func _menu_tap(p):
	var size = get_viewport_rect().size
	if p.y > size.y * 0.42 and p.y < size.y * 0.50:
		if p.x < size.x * 0.5:
			skin_index = (skin_index + skins.size() - 1) % skins.size()
		else:
			skin_index = (skin_index + 1) % skins.size()
	elif p.y >= size.y * 0.52 and p.y < size.y * 0.68 and head_textures.size() > 0:
		head_index = (head_index + 1) % head_textures.size() if p.x >= size.x * 0.5 else (head_index + head_textures.size() - 1) % head_textures.size()
	elif p.y >= size.y * 0.69 and p.y < size.y * 0.83 and body_textures.size() > 0:
		body_index = (body_index + 1) % body_textures.size() if p.x >= size.x * 0.5 else (body_index + body_textures.size() - 1) % body_textures.size()
	elif p.y >= size.y * 0.84 and p.y < size.y * 0.90:
		selected_region = "usa" if selected_region == "asia" else "asia"
	elif p.y > size.y * 0.90:
		_start_game()

func _start_game():
	if player_name_input != null:
		player_name_input.hide()
	network_ready = false
	_reset_player(true)
	mode = "game"
	remote_players.clear()
	ws_join_sent = false
	if SERVER_BASE_URL == "":
		ws_status = "SERVER NOT DEPLOYED"
		return
	_connect_network()

func _connect_network():
	if mode != "game" or SERVER_BASE_URL == "":
		return
	network_ready = false
	ws = WebSocketClient.new()
	ws_join_sent = false
	ws_text_mode_set = false
	ws_send_timer = 0.0
	ws_reconnect_timer = 0.0
	var endpoint = SERVER_BASE_URL.rstrip("/") + "/" + selected_region
	var error = ws.connect_to_url(endpoint)
	if error != OK:
		ws_status = "CONNECT ERROR " + str(error)
	else:
		ws_status = "CONNECTING"

func _network_poll(delta):
	if ws == null:
		if mode == "game":
			network_ready = false
		return
	ws.poll()
	var status = ws.get_connection_status()
	if status == WebSocketClient.CONNECTION_CONNECTED:
		network_ready = true
		ws_reconnect_timer = 0.0
		var connected_peer = ws.get_peer(1)
		if connected_peer != null and not ws_text_mode_set:
			# Cloudflare Worker expects JSON text frames, not binary WebSocket messages.
			connected_peer.set_write_mode(WebSocketPeer.WRITE_MODE_TEXT)
			ws_text_mode_set = true
		if not ws_join_sent:
			_send_network_packet({"type":"join", "name":_get_player_name(), "color":player.color.to_html(false)})
			ws_join_sent = true
			ws_status = "ONLINE " + selected_region.to_upper()
		if mode == "game":
			ws_send_timer += delta
			if ws_send_timer >= 0.05:
				ws_send_timer = 0.0
				_send_player_state()
	elif status == WebSocketClient.CONNECTION_CONNECTING:
		network_ready = false
		ws_status = "CONNECTING"
	elif status == WebSocketClient.CONNECTION_DISCONNECTED:
		network_ready = false
		ws_join_sent = false
		if mode == "game":
			ws_status = "DISCONNECTED - RECONNECTING"
			ws_reconnect_timer += delta
			if ws_reconnect_timer >= WS_RECONNECT_DELAY:
				_connect_network()
	while ws != null and ws.get_peer(1) != null and ws.get_peer(1).get_available_packet_count() > 0:
		var raw = ws.get_peer(1).get_packet().get_string_from_utf8()
		var parsed = JSON.parse(raw)
		if parsed.error == OK:
			_handle_network_packet(parsed.result)

func _send_network_packet(packet):
	if ws == null or ws.get_connection_status() != WebSocketClient.CONNECTION_CONNECTED:
		return
	var peer = ws.get_peer(1)
	if peer != null:
		peer.put_packet(JSON.print(packet).to_utf8())

func _send_player_state():
	var points = []
	for i in range(min(player.body.size(), 60)):
		points.append({"x":player.body[i].x, "y":player.body[i].y})
	_send_network_packet({"type":"state", "player":{
		"x":player.pos.x, "y":player.pos.y, "angle":player.angle,
		"score":score, "length":player.length, "head":head_index, "bodyStyle":body_index, "body":points
	}})

func _handle_network_packet(packet):
	var kind = str(packet.get("type", ""))
	if kind == "connected":
		_apply_room_config(packet.get("config", {}))
	elif kind == "roster":
		for entry in packet.get("players", []):
			remote_players[str(entry.get("id", ""))] = entry
			_seed_remote_render(str(entry.get("id", "")), entry)
	elif kind == "player_joined":
		var entry = packet.get("player", {})
		remote_players[str(entry.get("id", ""))] = entry
		_seed_remote_render(str(entry.get("id", "")), entry)
	elif kind == "player_left":
		remote_players.erase(str(packet.get("id", "")))
		remote_render.erase(str(packet.get("id", "")))
	elif kind == "room_config":
		_apply_room_config(packet.get("config", {}))
	elif kind == "state":
		var entry = packet.get("player", {})
		var id = str(entry.get("id", ""))
		if id != "":
			remote_players[id] = entry
			if not remote_render.has(id):
				_seed_remote_render(id, entry)
	elif kind == "player_dead":
		var dead_id = str(packet.get("id", ""))
		remote_players.erase(dead_id)
		remote_render.erase(dead_id)
		_add_network_death_food(packet)

func _apply_room_config(config):
	room_config = config.duplicate(true)
	var configured_width = clamp(float(config.get("worldWidth", world_size.x)), 500.0, 30000.0)
	var configured_height = clamp(float(config.get("worldHeight", world_size.y)), 500.0, 30000.0)
	var arena_diameter = max(configured_width, configured_height)
	var old_world_size = world_size
	world_size = Vector2(arena_diameter, arena_diameter)
	room_boost_multiplier = clamp(float(config.get("boostMultiplier", room_boost_multiplier)), 1.0, 3.0)
	room_food_rate = clamp(float(config.get("foodRate", room_food_rate)), 0.1, 10.0)
	_sync_bots(int(config.get("botCount", bots.size())))
	if player.has("speed"):
		player.speed = clamp(float(config.get("speed", player.speed)), 50.0, 500.0)
	# Room size can arrive after initial food spawn. Rebuild food positions
	# against the final circular arena so no pellets remain outside its edge.
	if old_world_size != world_size:
		player.pos = world_size * 0.5
		player.body.clear()
		for segment in range(int(player.length) + 2):
			player.body.append(player.pos - Vector2(segment * 12.0, 0.0))
		for bot in bots:
			bot.pos = _random_world_position(180.0)
			bot.body.clear()
			for segment in range(int(bot.length) + 2):
				bot.body.append(bot.pos - Vector2(segment * 12.0, 0.0))
			bot.target = bot.pos
		foods.clear()
		for food_index in range(FOOD_COUNT):
			_spawn_food(_random_world_position(60.0))
	else:
		var arena_center = world_size * 0.5
		var arena_radius = world_size.x * 0.5 - 60.0
		var offset = player.pos - arena_center
		if offset.length() > arena_radius:
			player.pos = arena_center + offset.normalized() * arena_radius

func _sync_bots(count):
	count = clamp(count, 0, MAX_BOTS)
	while bots.size() > count:
		bots.pop_back()
	while bots.size() < count:
		var index = bots.size()
		var pos = _random_world_position(180.0)
		var color = Color.from_hsv(fmod(index * 0.137 + 0.08, 1.0), 0.78, 1.0)
		var body = []
		var angle = rng.randf_range(-PI, PI)
		for segment in range(16):
			body.append(pos - Vector2(cos(angle), sin(angle)) * segment * 12.0)
		bots.append({"name": bot_names[index % bot_names.size()] + str(index + 1), "pos": pos, "angle": angle, "speed": rng.randf_range(115.0, 155.0), "body": body, "length": 14, "color": color, "think": 0.0, "food_check": 0.0, "target": pos})

func _update_bots(delta):
	for bot in bots:
		bot.think -= delta
		if bot.think <= 0.0:
			bot.think = rng.randf_range(0.5, 1.5)
			var nearest = null
			var nearest_dist = 100000000.0
			for food_index in range(0, foods.size(), 12):
				var food = foods[food_index]
				var d = bot.pos.distance_squared_to(food.pos)
				if d < nearest_dist:
					nearest_dist = d
					nearest = food.pos
			if nearest != null and nearest_dist < 850.0 * 850.0:
				bot.target = nearest
			else:
				bot.target = bot.pos + Vector2(rng.randf_range(-600, 600), rng.randf_range(-600, 600))
		var desired = (bot.target - bot.pos).normalized()
		if desired.length() > 0.1:
			var target_angle = desired.angle()
			var turn = wrapf(target_angle - bot.angle, -PI, PI)
			bot.angle += clamp(turn, -delta * 2.8, delta * 2.8)
		bot.pos += Vector2(cos(bot.angle), sin(bot.angle)) * bot.speed * delta
		var center = world_size * 0.5
		var radius = min(world_size.x, world_size.y) * 0.5 - 40.0
		var offset = bot.pos - center
		if offset.length() > radius:
			bot.pos = center + offset.normalized() * radius
			bot.angle = (center - bot.pos).angle()
		if bot.body.empty() or bot.body[0].distance_to(bot.pos) >= 12.0:
			bot.body.push_front(bot.pos)
		while bot.body.size() > int(bot.length) + 2:
			bot.body.pop_back()

func _collect_bot_food():
	for bot in bots:
		bot.food_check = float(bot.get("food_check", 0.0)) - get_process_delta_time()
		if bot.food_check > 0.0:
			continue
		bot.food_check = 0.50
		for i in range(foods.size() - 1, -1, -1):
			if bot.pos.distance_to(foods[i].pos) < 30.0:
				foods.remove(i)
				bot.length = min(500, int(bot.length) + 1)
				_spawn_food(_random_world_position(45.0))
				break

func _update_worm(w, delta, is_player):
	var target_angle = w.angle
	if joystick_vector.length() > 0.08:
		target_angle = joystick_vector.angle()
	var diff = wrapf(target_angle - w.angle, -PI, PI)
	w.angle += clamp(diff, -delta * 7.2, delta * 7.2)
	var speed = w.speed if is_player else 145.0
	if is_player and boost:
		# x2/x5/x10 pickups affect food score only. Boost movement is a fixed,
		# non-stacking multiplier so repeated pickups cannot multiply movement.
		speed *= clamp(room_boost_multiplier, 1.0, 1.55)
	var previous_head = w.body[0] if not w.body.empty() else w.pos
	w.pos += Vector2(cos(w.angle), sin(w.angle)) * speed * delta
	var arena_center = world_size * 0.5
	var arena_radius = min(world_size.x, world_size.y) * 0.5 - 35.0
	var from_center = w.pos - arena_center
	if from_center.length() > arena_radius:
		w.pos = arena_center + from_center.normalized() * arena_radius
		w.angle = (arena_center - w.pos).angle()
	# Insert every 12 world units, even when a long frame/boost moves the
	# head much farther. This keeps the whole body following the head evenly.
	var gap = previous_head.distance_to(w.pos)
	if gap >= 12.0:
		var trail_dir = (w.pos - previous_head).normalized()
		while gap >= 12.0:
			previous_head += trail_dir * 12.0
			w.body.push_front(previous_head)
			gap -= 12.0
	var wanted = max(12, int(w.length) + 2)
	while w.body.size() > wanted:
		w.body.pop_back()

func _collect_food():
	for i in range(foods.size() - 1, -1, -1):
		if player.pos.distance_to(foods[i].pos) < 34:
			var food_value = int(foods[i].get("value", 10 * score_multiplier))
			foods.remove(i)
			food_eaten += 1
			player.length = min(1200, int(player.length) + 1)
			score += max(1, food_value)
			var p = _random_world_position(45.0)
			_spawn_food(p)
			for extra in range(max(0, int(ceil(room_food_rate)) - 1)):
				_spawn_food(_random_world_position(45.0))


func _random_world_position(margin = 40.0):
	var center = world_size * 0.5
	var radius = max(100.0, min(world_size.x, world_size.y) * 0.5 - margin)
	var angle = rng.randf_range(-PI, PI)
	var distance = sqrt(rng.randf()) * radius
	return center + Vector2(cos(angle), sin(angle)) * distance

func _spawn_powerup():
	var kinds = [2.0, 5.0, 10.0]
	var multiplier = kinds[rng.randi_range(0, kinds.size() - 1)]
	powerups.append({"pos": _random_world_position(100.0), "multiplier": multiplier})

func _collect_powerups():
	for i in range(powerups.size() - 1, -1, -1):
		if player.pos.distance_to(powerups[i].pos) < 42.0:
			boost_multiplier = powerups[i].multiplier
			score_multiplier = int(powerups[i].multiplier)
			boost_time_left = 12.0
			powerups.remove(i)
			_spawn_powerup()

func _draw():
	var screen = get_viewport_rect().size
	if mode == "menu":
		_draw_menu(screen)
	else:
		draw_rect(Rect2(Vector2.ZERO, screen), Color("#07111e"))
		draw_set_transform(screen * 0.5 - camera_pos * camera_zoom, 0, Vector2(camera_zoom, camera_zoom))
		_draw_world()
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		_draw_hud(screen)
		if mode == "game" and not network_ready:
			_draw_connection_overlay(screen)
		if mode == "dead":
			draw_rect(Rect2(Vector2.ZERO, screen), Color(0.01, 0.03, 0.06, 0.72))
			draw_string(get_font(), Vector2(screen.x * 0.5 - 75, screen.y * 0.46), "WORM LOST", Color("#ff6677"))
			draw_string(get_font(), Vector2(screen.x * 0.5 - 105, screen.y * 0.55), "Tap to respawn", Color.white)

func _draw_connection_overlay(size):
	var panel_size = Vector2(min(420.0, size.x - 36.0), 220.0)
	var panel_pos = (size - panel_size) * 0.5
	network_retry_rect = Rect2(panel_pos + Vector2(35.0, 142.0), Vector2(panel_size.x - 70.0, 52.0))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.02, 0.05, 0.76))
	draw_rect(Rect2(panel_pos, panel_size), Color("#102637"))
	draw_rect(Rect2(panel_pos, panel_size), Color("#32c9d5"), false, 2.0)
	draw_string(get_font(), panel_pos + Vector2(28.0, 48.0), "INTERNET CONNECTION LOST", Color("#ffffff"))
	var message = "Connecting..." if ws_status == "CONNECTING" else "Check your internet and retry."
	draw_string(get_font(), panel_pos + Vector2(28.0, 88.0), message, Color("#b9dce8"))
	draw_rect(network_retry_rect, Color("#20bd78"))
	draw_string(get_font(), network_retry_rect.position + Vector2(network_retry_rect.size.x * 0.5 - 35.0, 33.0), "RETRY", Color.white)

func _draw_menu(size):
	if player_name_input != null:
		player_name_input.show()
	draw_rect(Rect2(Vector2.ZERO, size), Color("#102331"))
	for i in range(18):
		var x = fmod(i * 127.0 + world_time * 12.0, size.x)
		draw_circle(Vector2(x, fmod(i * 61.0, size.y)), 2, Color(0.3, 0.7, 0.8, 0.25))
	draw_string(get_font(), Vector2(size.x * 0.5 - 170, size.y * 0.10), "WORM ARENA", Color("#f4fbff"))
	draw_string(get_font(), Vector2(size.x * 0.5 - 90, size.y * 0.22), "PLAYER NAME", Color("#9bb5c4"))
	draw_string(get_font(), Vector2(size.x * 0.5 - 100, size.y * 0.31), "BODY COLOR", Color("#9bb5c4"))
	draw_circle(Vector2(size.x * 0.5, size.y * 0.39), 18, skins[skin_index])
	draw_string(get_font(), Vector2(size.x * 0.5 - 100, size.y * 0.46), "<   CHANGE COLOR   >", Color.white)
	draw_string(get_font(), Vector2(size.x * 0.5 - 125, size.y * 0.53), "HEAD  " + str(head_index + 1) + " / " + str(max(1, head_textures.size())), Color("#9bb5c4"))
	if head_textures.size() > 0 and head_textures[head_index] != null:
		draw_texture_rect(head_textures[head_index], Rect2(Vector2(size.x * 0.5 - 24, size.y * 0.56), Vector2(48, 48)), false)
	else:
		_draw_head(Vector2(size.x * 0.5, size.y * 0.60), 0.0, skins[skin_index], head_index, 1.0)
	draw_string(get_font(), Vector2(size.x * 0.5 - 110, size.y * 0.68), "<   CHANGE HEAD   >", Color.white)
	draw_string(get_font(), Vector2(size.x * 0.5 - 125, size.y * 0.73), "BODY  " + str(body_index + 1) + " / " + str(max(1, body_textures.size())), Color("#9bb5c4"))
	if body_textures.size() > 0 and body_textures[body_index] != null:
		draw_texture_rect(body_textures[body_index], Rect2(Vector2(size.x * 0.5 - 48, size.y * 0.76), Vector2(96, 24)), false)
	draw_string(get_font(), Vector2(size.x * 0.5 - 110, size.y * 0.83), "<   CHANGE BODY   >", Color.white)
	draw_string(get_font(), Vector2(size.x * 0.5 - 100, size.y * 0.88), "REGION: " + selected_region.to_upper() + " (TAP)", Color("#9bd8ee"))
	draw_rect(Rect2(size.x * 0.5 - 110, size.y * 0.91, 220, 46), Color("#20bd78"))
	draw_string(get_font(), Vector2(size.x * 0.5 - 43, size.y * 0.91 + 30), "PLAY", Color.white)

func _draw_world():
	# Circular arena; only draw the arena and food visible in the camera window.
	var center = world_size * 0.5
	var radius = min(world_size.x, world_size.y) * 0.5 - 20.0
	var view = get_viewport_rect().size / max(0.01, camera_zoom)
	var view_rect = Rect2(camera_pos - view * 0.5 - Vector2(40, 40), view + Vector2(80, 80))
	draw_circle(center, radius + 500.0, Color("#081522"))
	draw_circle(center, radius, Color("#0878d1"))
	draw_arc(center, radius, 0.0, TAU, 180, Color("#19d9c0"), 18.0, true)
	draw_arc(center, radius - 12.0, 0.0, TAU, 180, Color(0.35, 0.78, 1.0, 0.65), 2.0, true)
	for f in foods:
		if view_rect.has_point(f.pos) and f.pos.distance_squared_to(center) <= radius * radius:
			# Lightweight pellet: one small flat circle, no highlight pass.
			draw_circle(f.pos, f.size, f.color)
	for powerup in powerups:
		var pc = Color("#ffd447")
		if powerup.multiplier == 5.0:
			pc = Color("#ff8b35")
		elif powerup.multiplier == 10.0:
			pc = Color("#ff4f75")
		draw_circle(powerup.pos, 19.0, pc.darkened(0.25))
		draw_circle(powerup.pos, 15.0, pc)
		draw_string(get_font(), powerup.pos + Vector2(-12, 5), "x" + str(int(powerup.multiplier)), Color("#17202a"))
	_draw_worm(player)
	for bot in bots:
		_draw_bot(bot)
	for id in remote_players.keys():
		_draw_remote_worm(remote_players[id])

func _draw_bot(bot):
	var pts = _smooth_body_points(PoolVector2Array(bot.body))
	if pts.size() < 2:
		return
	draw_polyline(pts, Color("#08233d"), 34.0, true)
	draw_polyline(pts, bot.color.darkened(0.08), 29.0, true)
	draw_polyline(pts, bot.color.lightened(0.12), 19.0, true)
	draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.24), 5.0, true)
	draw_circle(bot.pos, 15.0, bot.color.lightened(0.18))
	draw_string(get_font(), bot.pos + Vector2(-22, -24), str(bot.name), Color("#e9f7ff"))

func _seed_remote_render(id, state):
	var pos = Vector2(float(state.get("x", 0.0)), float(state.get("y", 0.0)))
	var points = []
	for point in state.get("body", []):
		points.append(Vector2(float(point.get("x", pos.x)), float(point.get("y", pos.y))))
	remote_render[id] = {"pos":pos, "body":points}

func _update_remote_smoothing(delta):
	var blend = 1.0 - exp(-delta * 10.0)
	for id in remote_players.keys():
		var state = remote_players[id]
		var target = Vector2(float(state.get("x", 0.0)), float(state.get("y", 0.0)))
		if not remote_render.has(id):
			_seed_remote_render(id, state)
			continue
		var render = remote_render[id]
		render.pos = render.pos.linear_interpolate(target, blend)
		var target_body = state.get("body", [])
		var smoothed = []
		var old_body = render.get("body", [])
		for i in range(target_body.size()):
			var point = Vector2(float(target_body[i].get("x", target.x)), float(target_body[i].get("y", target.y)))
			if i < old_body.size():
				point = old_body[i].linear_interpolate(point, blend)
			smoothed.append(point)
		render.body = smoothed
		remote_render[id] = render

func _draw_remote_worm(w):
	var render = remote_render.get(str(w.get("id", "")), {})
	var body = render.get("body", w.get("body", []))
	if body.size() < 2:
		return
	var raw_points = PoolVector2Array()
	for p in body:
		if p is Vector2:
			raw_points.append(p)
		else:
			raw_points.append(Vector2(float(p.get("x", 0)), float(p.get("y", 0))))
	var body_points = _smooth_body_points(raw_points)
	var shadow_points = PoolVector2Array()
	for point in body_points:
		shadow_points.append(point + Vector2(2.0, 4.0))
	var color = Color(str(w.get("color", "#27a4ff")))
	var scale_factor = clamp(1.0 + max(0.0, float(w.get("length", 14)) - 14.0) * 0.004, 1.0, 1.85)
	draw_polyline(shadow_points, Color(0.0, 0.0, 0.0, 0.24), 36.0 * scale_factor, true)
	draw_polyline(body_points, Color("#08233d"), 34.0 * scale_factor, true)
	draw_polyline(body_points, color.darkened(0.08), 29.0 * scale_factor, true)
	draw_polyline(body_points, color.lightened(0.12), 19.0 * scale_factor, true)
	draw_polyline(body_points, Color(1.0, 1.0, 1.0, 0.24), 5.0 * scale_factor, true)
	var head = render.get("pos", Vector2(float(w.get("x", body_points[0].x)), float(w.get("y", body_points[0].y))))
	_draw_body_texture(body_points, scale_factor, int(w.get("bodyStyle", 0)))
	_draw_head(head, float(w.get("angle", 0.0)), color, int(w.get("head", 0)), scale_factor, int(w.get("head", 0)))
	draw_string(get_font(), head + Vector2(-24, -24), str(w.get("name", "Player")), Color.white)

func _smooth_body_points(source):
	# Add one Catmull-Rom midpoint between samples to soften sharp bends
	# without creating a high-resolution mesh or extra draw calls.
	if source.size() < 3:
		return source
	var smooth = PoolVector2Array()
	smooth.append(source[0])
	for i in range(source.size() - 1):
		var p0 = source[max(0, i - 1)]
		var p1 = source[i]
		var p2 = source[i + 1]
		var p3 = source[min(source.size() - 1, i + 2)]
		var t = 0.5
		var t2 = t * t
		var t3 = t2 * t
		var midpoint = 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
		smooth.append(midpoint)
		smooth.append(p2)
	return smooth

func _draw_worm(w):
	if w.body.size() < 2:
		return
	var raw_points = PoolVector2Array()
	for p in w.body:
		raw_points.append(p)
	var body_points = _smooth_body_points(raw_points)
	var shadow_points = PoolVector2Array()
	for point in body_points:
		shadow_points.append(point + Vector2(2.0, 4.0))
	var scale_factor = clamp(1.0 + max(0.0, float(w.length) - 14.0) * 0.004, 1.0, 1.85)
	draw_polyline(shadow_points, Color(0.0, 0.0, 0.0, 0.24), 36.0 * scale_factor, true)
	draw_polyline(body_points, Color("#08233d"), 34.0 * scale_factor, true)
	draw_polyline(body_points, w.color.darkened(0.08), 29.0 * scale_factor, true)
	draw_polyline(body_points, w.color.lightened(0.12), 19.0 * scale_factor, true)
	draw_polyline(body_points, Color(1.0, 1.0, 1.0, 0.24), 5.0 * scale_factor, true)
	_draw_body_texture(body_points, scale_factor, body_index)
	_draw_head(w.body[0], w.angle, w.color, head_index, scale_factor, head_index)

func _draw_body_texture(points, scale_factor = 1.0, texture_index = -1):
	var selected = body_index if texture_index < 0 else texture_index
	if body_textures.empty() or selected < 0 or selected >= body_textures.size() or body_textures[selected] == null:
		return
	var texture = body_textures[selected]
	for i in range(0, points.size() - 1, 3):
		var direction = points[i + 1] - points[i]
		if direction.length_squared() < 0.01:
			continue
		draw_set_transform(points[i], direction.angle(), Vector2(scale_factor, scale_factor))
		draw_texture_rect(texture, Rect2(-18, -12, 36, 24), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_head(head, angle, color, style, scale_factor = 1.0, texture_index = -1):
	var selected = head_index if texture_index < 0 else texture_index
	if selected >= 0 and selected < head_textures.size() and head_textures[selected] != null:
		draw_set_transform(head, angle, Vector2(scale_factor, scale_factor))
		draw_texture_rect(head_textures[selected], Rect2(-22, -22, 44, 44), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var forward = Vector2(cos(angle), sin(angle))
	var side = Vector2(-forward.y, forward.x)
	var radius = 17.0 * scale_factor
	draw_circle(head + Vector2(2.0, 3.0), radius + 1.5, Color(0.0, 0.0, 0.0, 0.25))
	draw_circle(head, radius, color.darkened(0.24))
	draw_circle(head, radius - 2.0 * scale_factor, color.lightened(0.16))
	if style == 0:
		draw_circle(head + forward * 3.0 * scale_factor, radius * 0.72, color.lightened(0.20))
	elif style == 1:
		draw_colored_polygon(PoolVector2Array([head + forward * 24.0 * scale_factor, head + side * 15.0 * scale_factor, head - forward * 16.0 * scale_factor, head - side * 15.0 * scale_factor]), color.lightened(0.20))
	elif style == 2:
		draw_arc(head, radius * 0.82, 0.0, TAU, 32, Color("#f8dc74"), 3.0 * scale_factor, true)
	elif style == 3:
		draw_circle(head + forward * 3.0 * scale_factor, radius * 0.48, Color("#ffffff"))
		draw_circle(head - forward * 4.0 * scale_factor, radius * 0.22, color.darkened(0.30))
	else:
		draw_arc(head, radius * 0.72, PI * 0.1, PI * 0.9, 20, Color("#ffffff"), 3.0 * scale_factor, true)
	for eye_side in [-1.0, 1.0]:
		var eye = head + forward * 7.0 * scale_factor + side * eye_side * 7.0 * scale_factor
		draw_circle(eye, 4.8 * scale_factor, Color.white)
		draw_circle(eye + forward * 1.4 * scale_factor, 2.5 * scale_factor, Color("#14232c"))

func _draw_hud(size):
	# Compact minimap at upper-left: player and currently known remote_state snakes.
	_draw_minimap(Vector2(18, 72), Vector2(190, 190))
	_draw_leaderboard(size)
	draw_rect(Rect2(12, 12, 310, 48), Color(0.01, 0.06, 0.10, 0.78))
	draw_rect(Rect2(12, 12, 310, 48), Color(0.16, 0.85, 0.78, 0.7), false, 2)
	draw_string(get_font(), Vector2(24, 32), "SCORE " + str(score) + "  +" + str(10 * score_multiplier) + " / FOOD", Color.white)
	draw_string(get_font(), Vector2(24, 51), "LENGTH " + str(player.length) + "   SCORE MULTI x" + str(score_multiplier), Color("#a9f5e9"))
	var jc = Vector2(94, size.y - 112)
	if joystick_active:
		jc = joystick_center
	draw_circle(jc, joystick_radius, Color(0.12, 0.45, 0.58, 0.30))
	draw_arc(jc, joystick_radius, 0.0, TAU, 32, Color(0.35, 0.85, 0.95, 0.72), 3.0, true)
	draw_circle(jc + joystick_vector * 35.0, 23.0, Color(0.55, 0.90, 1.0, 0.88))
	var bc = Vector2(size.x - 76, size.y - 112)
	draw_circle(bc, 48.0, Color(0.05, 0.38, 0.62, 0.38))
	draw_arc(bc, 48.0, 0.0, TAU, 36, Color(0.35, 0.82, 1.0, 0.9), 4.0, true)
	draw_circle(bc, 35.0, Color(0.10, 0.62, 0.88, 0.78) if boost else Color(0.12, 0.42, 0.62, 0.72))
	draw_string(get_font(), Vector2(bc.x - 28, bc.y + 5), "BOOST", Color.white)
	draw_string(get_font(), Vector2(18, size.y - 22), "JOYSTICK: MOVE  |  " + ws_status, Color("#d8f4ff"))

func _draw_minimap(pos, map_size):
	# Circular radar panel with a clipped-to-circle coordinate layout.
	var radius = min(map_size.x, map_size.y) * 0.5
	var center = pos + map_size * 0.5
	draw_circle(center + Vector2(0, 3), radius + 2.0, Color(0.0, 0.0, 0.0, 0.35))
	draw_circle(center, radius, Color(0.01, 0.04, 0.08, 0.92))
	draw_circle(center, radius * 0.72, Color(0.10, 0.30, 0.38, 0.28))
	draw_arc(center, radius, 0.0, TAU, 64, Color(0.25, 0.90, 0.86, 0.95), 3.0, true)
	draw_arc(center, radius * 0.72, 0.0, TAU, 64, Color(0.25, 0.78, 0.86, 0.38), 1.0, true)
	draw_line(center + Vector2(-radius * 0.72, 0), center + Vector2(radius * 0.72, 0), Color(0.25, 0.78, 0.86, 0.22), 1.0)
	draw_line(center + Vector2(0, -radius * 0.72), center + Vector2(0, radius * 0.72), Color(0.25, 0.78, 0.86, 0.22), 1.0)
	var map_radius = radius - 12.0
	var self_offset = Vector2((player.pos.x / max(1.0, world_size.x) - 0.5) * 2.0, (player.pos.y / max(1.0, world_size.y) - 0.5) * 2.0) * map_radius
	if self_offset.length() > map_radius:
		self_offset = self_offset.normalized() * map_radius
	draw_circle(center + self_offset, 6.0, Color("#48ff9a"))
	draw_arc(center + self_offset, 9.0, 0.0, TAU, 24, Color(0.28, 1.0, 0.62, 0.85), 1.5, true)
	for bot in bots:
		var bot_offset = Vector2((bot.pos.x / max(1.0, world_size.x) - 0.5) * 2.0, (bot.pos.y / max(1.0, world_size.y) - 0.5) * 2.0) * map_radius
		if bot_offset.length() <= map_radius:
			draw_circle(center + bot_offset, 4.0, bot.color)
	for id in remote_players.keys():
		var remote_state = remote_players[id]
		var offset = Vector2((float(remote_state.get("x", 0.0)) / max(1.0, world_size.x) - 0.5) * 2.0, (float(remote_state.get("y", 0.0)) / max(1.0, world_size.y) - 0.5) * 2.0) * map_radius
		if offset.length() <= map_radius:
			var dot_color = Color(str(remote_state.get("color", "#36aaff")))
			draw_circle(center + offset, 4.5, dot_color)
	draw_string(get_font(), center + Vector2(-15, -radius + 20), "MAP", Color("#d9faff"))

func _draw_leaderboard(size):
	var board_pos = Vector2(size.x - 190, 12)
	var board_size = Vector2(178, 154)
	draw_rect(Rect2(board_pos, board_size), Color(0.01, 0.04, 0.08, 0.82))
	draw_rect(Rect2(board_pos, board_size), Color(0.25, 0.78, 0.86, 0.85), false, 2.0)
	draw_string(get_font(), board_pos + Vector2(10, 20), "LEADERBOARD", Color("#f5dc78"))
	var rows = [{"name":"YOU", "score":score, "color":player.color}]
	for bot in bots:
		rows.append({"name":str(bot.name), "score":int(bot.length) * 10, "color":bot.color})
	for id in remote_players.keys():
		var remote_state = remote_players[id]
		rows.append({"name":str(remote_state.get("name", "Player")), "score":int(remote_state.get("score", 0)), "color":Color(str(remote_state.get("color", "#36aaff")))})
	rows.sort_custom(self, "_leaderboard_desc")
	for i in range(min(rows.size(), 6)):
		var row = rows[i]
		var row_color = row.color
		draw_circle(board_pos + Vector2(12, 39 + i * 19), 4.0, row_color)
		var label = str(i + 1) + ". " + str(row.name).substr(0, 10)
		draw_string(get_font(), board_pos + Vector2(22, 43 + i * 19), label, Color.white)
		draw_string(get_font(), board_pos + Vector2(132, 43 + i * 19), str(row.score), Color("#b9f4e8"))

func _leaderboard_desc(a, b):
	return int(a.score) > int(b.score)

func get_font():
	return font

func _add_network_death_food(packet):
	var color = Color(str(packet.get("color", "#27a4ff")))
	for item in packet.get("foods", []):
		if foods.size() >= MAX_FOODS:
			foods.remove(0)
		foods.append({"pos":Vector2(float(item.get("x", 0.0)), float(item.get("y", 0.0))), "color":color.lightened(0.12), "size":2.2, "art":0, "value":max(1, int(item.get("value", 10)) )})

func _spawn_food(p):
	if foods.size() >= MAX_FOODS:
		return
	foods.append({"pos": p, "color": Color.from_hsv(rng.randf(), 0.72, 1.0), "size": rng.randf_range(1.8, 2.6), "art": 0})

func _check_collisions():
	# Only the snake whose HEAD hits another snake's BODY dies.
	# A bot head hitting the player's body must never kill the player.
	for i in range(bots.size() - 1, -1, -1):
		var bot = bots[i]
		if _head_hits_body(player, bot, false):
			_die_player("Snake collision")
			return
		if _head_hits_body(bot, player, false):
			_die_bot(i)
	# Bot heads also collide with other bot bodies; the struck bot drops food.
	for i in range(bots.size() - 1, -1, -1):
		if i >= bots.size():
			continue
		var bot_hit = false
		for j in range(bots.size()):
			if i == j or j >= bots.size():
				continue
			if _head_hits_body(bots[i], bots[j], false):
				_die_bot(i)
				bot_hit = true
				break
		if bot_hit:
			continue
	# Online remote_state snakes: player head vs remote_state body kills player;
	# remote_state head vs player body kills that remote_state snake, not the player.
	for id in remote_players.keys():
		var remote_state = remote_players[id]
		if _head_hits_remote_body(player, remote_state):
			_die_player("Snake collision")
			return
		if _remote_head_hits_player_body(remote_state, player):
			_kill_remote_player(str(id), remote_state)

func _die_player(reason):
	mode = "dead"
	boost = false
	joystick_active = false
	joystick_touch_id = -1
	boost_touch_id = -1
	death_reason = reason
	var drops = _drop_worm_food(player)
	_send_network_packet({"type":"death", "score":score, "foods":drops, "color":player.color.to_html(false)})

func _die_bot(index):
	if index < 0 or index >= bots.size():
		return
	var bot = bots[index]
	_drop_worm_food(bot)
	bots.remove(index)
	# Keep the configured bot population stable after a short respawn delay.
	_sync_bots(int(room_config.get("botCount", bots.size() + 1)))

func _kill_remote_player(id, remote_state):
	if id == "":
		return
	var drops = []
	var body = remote_state.get("body", [])
	for i in range(0, min(body.size(), 60), 2):
		drops.append({"x":float(body[i].get("x", 0.0)), "y":float(body[i].get("y", 0.0))})
	_send_network_packet({"type":"opponent_dead", "id":id, "foods":drops, "color":str(remote_state.get("color", "#27a4ff"))})
	remote_players.erase(id)

func _head_hits_body(mover, target, own_body = false):
	var body = target.get("body", [])
	if body.size() < 3:
		return false
	# Skip only the immediate neck area; include the tail end in collision checks.
	var first_segment = 8 if own_body else 1
	var last_segment = body.size() - 1
	for j in range(first_segment, last_segment):
		var a = body[j]
		var b = body[j + 1]
		var ab = b - a
		var ab_len_sq = ab.length_squared()
		if ab_len_sq <= 0.001:
			continue
		var t = clamp((mover.pos - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		var closest = a + ab * t
		if mover.pos.distance_squared_to(closest) < 1600.0:
			return true
	return false

func _head_hits_remote_body(mover, target):
	var body = target.get("body", [])
	if body.size() < 3:
		return false
	for j in range(1, body.size() - 1):
		var a = Vector2(float(body[j].get("x", 0.0)), float(body[j].get("y", 0.0)))
		var b = Vector2(float(body[j + 1].get("x", 0.0)), float(body[j + 1].get("y", 0.0)))
		var ab = b - a
		var ab_len_sq = ab.length_squared()
		if ab_len_sq <= 0.001:
			continue
		var t = clamp((mover.pos - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		if mover.pos.distance_squared_to(a + ab * t) < 1600.0:
			return true
	return false

func _remote_head_hits_player_body(remote_state, target):
	var head = Vector2(float(remote_state.get("x", 0.0)), float(remote_state.get("y", 0.0)))
	var body = target.get("body", [])
	if body.size() < 3:
		return false
	for j in range(1, body.size() - 1):
		var a = body[j]
		var b = body[j + 1]
		var ab = b - a
		var ab_len_sq = ab.length_squared()
		if ab_len_sq <= 0.001:
			continue
		var t = clamp((head - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		if head.distance_squared_to(a + ab * t) < 1600.0:
			return true
	return false

func _drop_worm_food(w):
	# Split the dead snake's score across its dropped pellets. The total value
	# stays close to the lost score instead of every pellet awarding the full score.
	var count = int(ceil(min(w.body.size(), 60) / 2.0))
	var death_score = score if w == player else int(w.get("score", int(w.get("length", 1)) * 10))
	var pellet_value = max(1, int(floor(float(death_score) / max(1, count))))
	var drops = []
	while foods.size() + count > MAX_FOODS and foods.size() > 0:
		foods.remove(0)
	for i in range(0, min(w.body.size(), 60), 2):
		var point = w.body[i]
		foods.append({"pos": point, "color": w.color.lightened(0.12), "size": 2.2, "art": 0, "value": pellet_value})
		drops.append({"x":point.x, "y":point.y, "value":pellet_value})
	return drops
