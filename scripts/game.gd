extends Node3D
## Bola e colisões em coordenadas reais 3D; raquetes no plano XY.
const Flight = preload("res://scripts/flight.gd")
const HALF_W := 6.0
const HALF_H := 4.0
const END_Z := 10.0
const PADDLE_Z := 8.0
const PAD := Vector2(1.25, 0.9)
const RADIUS := 0.24
const WIN_SCORE := 7

var camera: Camera3D
var player: Node3D
var opponent: Node3D
var ball: MeshInstance3D
var floor_shadow: MeshInstance3D
var side_shadow: MeshInstance3D
var landing: Node3D
var trail: Array[MeshInstance3D] = []
var history: Array[Vector3] = []
var position_3d := Vector3.ZERO
var velocity := Vector3.ZERO
var spin := Vector3.ZERO
var player_motion := Vector2.ZERO
var opponent_motion := Vector2.ZERO
var flight_accumulator := 0.0
var spin_label: Label
var spin_sensitivity := 1.0
var spin_sensitivity_label: Label
var spin_sensitivity_slider: HSlider
var adjusting_spin := false
var player_target := Vector2.ZERO
var ai_target := Vector2.ZERO
var ai_clock := 0.0
var score := Vector2i.ZERO
var active := false
var paused := false
var finished := false
var serve_delay := 0.0
var serve_direction := 1.0
var score_label: Label
var status_label: Label
var depth_label: Label
var depth_bar: ProgressBar
var help_label: Label
var landing_help_enabled := true
var landing_help_toggle: CheckButton
var sound: AudioStreamPlayer
var sound_playback: AudioStreamGeneratorPlayback
var tone_left := 0.0
var tone_phase := 0.0
var tone_frequency := 440.0
var muted := false

func _ready() -> void:
	_build_world()
	_build_ui()
	_build_audio()
	_reset_match()

func _material(color: Color, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m

func _box(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = mat
	mesh.position = at
	parent.add_child(mesh)
	return mesh

func _frame(parent: Node3D, w: float, h: float, z: float, mat: Material, thick: float = 0.025) -> void:
	for x in [-w, w]:
		_box(parent, Vector3(x, 0, z), Vector3(thick, h * 2, thick), mat)
	for y in [-h, h]:
		_box(parent, Vector3(0, y, z), Vector3(w * 2, thick, thick), mat)

func _paddle(z: float, color: Color) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	node.position.z = z
	_box(node, Vector3.ZERO, Vector3(PAD.x * 2, PAD.y * 2, 0.14), _material(Color(color, 0.12)))
	_frame(node, PAD.x, PAD.y, 0, _material(color), 0.06)
	_box(node, Vector3.ZERO, Vector3(0.3, 0.035, 0.16), _material(color))
	_box(node, Vector3.ZERO, Vector3(0.035, 0.3, 0.16), _material(color))
	return node

func _build_world() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0, 0, 20)
	camera.fov = 65
	camera.near = 0.1
	add_child(camera)
	camera.make_current()
	var dim := _material(Color("263b57"))
	var grid := _material(Color("172a43"))
	var edge := _material(Color("537491"))
	_box(self, Vector3(0, -4.08, 0), Vector3(12.1, 0.1, 20), _material(Color("0b1729")))
	_box(self, Vector3(0, 0, -10.1), Vector3(12.1, 8.1, 0.1), _material(Color("101e32")))
	for z in range(-10, 11, 2):
		_frame(self, HALF_W, HALF_H, float(z), dim)
		_box(self, Vector3(0, -4, z), Vector3(12, 0.025, 0.025), grid)
	for x in range(-6, 7, 2):
		_box(self, Vector3(x, -4, 0), Vector3(0.025, 0.025, 20), grid)
		_box(self, Vector3(x, 0, -10), Vector3(0.02, 8, 0.02), grid)
	for y in range(-4, 5, 2):
		_box(self, Vector3(0, y, -10), Vector3(12, 0.02, 0.02), grid)
	for x in [-HALF_W, HALF_W]:
		for y in [-HALF_H, HALF_H]:
			_box(self, Vector3(x, y, 0), Vector3(0.045, 0.045, 20), edge)
	_frame(self, HALF_W, HALF_H, PADDLE_Z, _material(Color("258d96")), 0.05)
	_frame(self, HALF_W, HALF_H, -PADDLE_Z, _material(Color("ad6752")), 0.05)
	player = _paddle(PADDLE_Z, Color("62f2df"))
	opponent = _paddle(-PADDLE_Z, Color("ff9b76"))
	ball = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = RADIUS
	sphere.height = RADIUS * 2
	ball.mesh = sphere
	var ball_material := StandardMaterial3D.new()
	ball_material.albedo_color = Color("fff1c1")
	ball_material.roughness = 0.3
	ball_material.emission_enabled = true
	ball_material.emission = Color("5e4821")
	ball.material_override = ball_material
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -25, 0)
	light.light_energy = 1.6
	add_child(light)
	add_child(ball)
	for angle in [0.0, PI / 2.0]:
		var band := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = RADIUS - 0.016
		ring.outer_radius = RADIUS + 0.012
		ring.rings = 24
		ring.ring_segments = 8
		band.mesh = ring
		band.material_override = _material(Color("238d9c"))
		band.rotation.x = angle
		ball.add_child(band)
	floor_shadow = _box(self, Vector3.ZERO, Vector3(0.6, 0.015, 0.6), _material(Color(0.4, 0.85, 0.9, 0.45)))
	side_shadow = _box(self, Vector3.ZERO, Vector3(0.016, 0.35, 0.35), _material(Color(0.4, 0.85, 0.9, 0.35)))
	landing = Node3D.new()
	add_child(landing)
	_frame(landing, 0.33, 0.33, 0, _material(Color(1.0, 0.85, 0.5, 0.5)), 0.025)
	for i in range(12):
		var dot := MeshInstance3D.new()
		dot.mesh = sphere
		dot.material_override = _material(Color(1.0, 0.85, 0.5, 0.28 * (1.0 - i / 12.0)))
		dot.scale = Vector3.ONE * (0.75 - i * 0.04)
		add_child(dot)
		trail.append(dot)

func _label(parent: Node, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var title := _label(root, "P O N G   /   3 D", 18, Color("8da6c0"))
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.position.y = 20
	spin_label = _label(root, "EFEITO  0%", 16, Color("62f2df"))
	spin_label.position = Vector2(24, 26)
	spin_sensitivity_label = _label(root, "", 14, Color("8da6c0"))
	spin_sensitivity_label.position = Vector2(24, 52)
	spin_sensitivity_slider = HSlider.new()
	root.add_child(spin_sensitivity_slider)
	spin_sensitivity_slider.position = Vector2(24, 78)
	spin_sensitivity_slider.size = Vector2(210, 24)
	spin_sensitivity_slider.min_value = 0.25
	spin_sensitivity_slider.max_value = 2.0
	spin_sensitivity_slider.step = 0.05
	spin_sensitivity_slider.focus_mode = Control.FOCUS_NONE
	spin_sensitivity_slider.mouse_filter = Control.MOUSE_FILTER_STOP
	spin_sensitivity_slider.tooltip_text = "Sensibilidade do efeito do jogador: 0,25× a 2×. 1× é o padrão. Não altera o movimento da raquete nem a CPU."
	spin_sensitivity_slider.value_changed.connect(_set_spin_sensitivity)
	spin_sensitivity_slider.drag_started.connect(_begin_spin_adjustment)
	spin_sensitivity_slider.drag_ended.connect(_end_spin_adjustment)
	spin_sensitivity_slider.mouse_entered.connect(_hold_player_paddle)
	_set_spin_sensitivity(spin_sensitivity)
	score_label = _label(root, "", 32, Color("e7f4ff"))
	score_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	score_label.position.y = 47
	status_label = _label(root, "", 23, Color("fff1c1"))
	status_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	status_label.position.y -= 116
	depth_label = _label(root, "", 14, Color("8da6c0"))
	depth_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	depth_label.position.y -= 85
	depth_bar = ProgressBar.new()
	root.add_child(depth_bar)
	depth_bar.anchor_left = 0.35
	depth_bar.anchor_right = 0.65
	depth_bar.anchor_top = 1.0
	depth_bar.anchor_bottom = 1.0
	depth_bar.offset_top = -59
	depth_bar.offset_bottom = -52
	depth_bar.show_percentage = false
	depth_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_label = _label(root, "MOUSE  mover   ·   CLIQUE / ESPAÇO  sacar   ·   ESC  pausar   ·   R  reiniciar   ·   M  som", 14, Color("8da6c0"))
	help_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	help_label.position.y -= 32
	landing_help_toggle = CheckButton.new()
	root.add_child(landing_help_toggle)
	landing_help_toggle.anchor_left = 1.0
	landing_help_toggle.anchor_right = 1.0
	landing_help_toggle.offset_left = -270
	landing_help_toggle.offset_right = -20
	landing_help_toggle.offset_top = 20
	landing_help_toggle.offset_bottom = 60
	landing_help_toggle.focus_mode = Control.FOCUS_NONE
	landing_help_toggle.tooltip_text = "Mostrar ou ocultar o quadrado dourado de chegada da bola. Atalho: H."
	landing_help_toggle.button_pressed = landing_help_enabled
	landing_help_toggle.toggled.connect(_set_landing_help)
	_set_landing_help(landing_help_enabled)

func _set_spin_sensitivity(value: float) -> void:
	spin_sensitivity = clampf(value, 0.25, 2.0)
	spin_sensitivity_slider.set_value_no_signal(spin_sensitivity)
	spin_sensitivity_label.text = "Sensibilidade do efeito  %s×" % ("%.2f" % spin_sensitivity).replace(".", ",")

func _hold_player_paddle() -> void:
	player_target = Vector2(player.position.x, player.position.y)
	player_motion = Vector2.ZERO

func _begin_spin_adjustment() -> void:
	adjusting_spin = true
	_hold_player_paddle()

func _end_spin_adjustment(_value_changed: bool) -> void:
	adjusting_spin = false

func _set_landing_help(enabled: bool) -> void:
	landing_help_enabled = enabled
	landing_help_toggle.set_pressed_no_signal(enabled)
	landing_help_toggle.text = "Ajuda: %s (H)" % ("LIGADA" if enabled else "DESLIGADA")
	landing.visible = enabled and active and velocity.z > 0

func _build_audio() -> void:
	sound = AudioStreamPlayer.new()
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 22050
	generator.buffer_length = 0.1
	sound.stream = generator
	sound.volume_db = -16
	add_child(sound)
	sound.play()
	sound_playback = sound.get_stream_playback()

func _tone(frequency: float) -> void:
	tone_frequency = frequency
	tone_left = 0.07

func _audio() -> void:
	for i in range(sound_playback.get_frames_available()):
		var sample := 0.0
		if tone_left > 0 and not muted:
			sample = sin(tone_phase) * minf(tone_left * 30, 1.0)
			tone_phase += TAU * tone_frequency / 22050.0
			tone_left -= 1.0 / 22050.0
		sound_playback.push_frame(Vector2.ONE * sample)

func _unhandled_input(event: InputEvent) -> void:
	# Arrastar o controle, mesmo fora de sua área, não move a raquete nem saca.
	if adjusting_spin and (event is InputEventMouseMotion or event is InputEventMouseButton):
		return
	if event is InputEventMouseMotion:
		var origin := camera.project_ray_origin(event.position)
		var ray := camera.project_ray_normal(event.position)
		var hit := origin + ray * ((PADDLE_Z - origin.z) / ray.z)
		player_target = Vector2(clampf(hit.x, -HALF_W + PAD.x, HALF_W - PAD.x), clampf(hit.y, -HALF_H + PAD.y, HALF_H - PAD.y))
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				paused = not paused
				_update_status()
			KEY_R: _reset_match()
			KEY_H: _set_landing_help(not landing_help_enabled)
			KEY_M:
				muted = not muted
				help_label.text = "MOUSE  mover   ·   CLIQUE / ESPAÇO  sacar   ·   ESC  pausar   ·   R  reiniciar   ·   M  som " + ("OFF" if muted else "ON")
			KEY_SPACE: _serve()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_serve()

func _reset_match() -> void:
	score = Vector2i.ZERO
	finished = false
	paused = false
	active = false
	serve_delay = 0
	serve_direction = 1
	position_3d = Vector3.ZERO
	velocity = Vector3.ZERO
	spin = Vector3.ZERO
	player_motion = Vector2.ZERO
	opponent_motion = Vector2.ZERO
	flight_accumulator = 0.0
	ball.rotation = Vector3.ZERO
	player.position = Vector3(0, 0, PADDLE_Z)
	opponent.position = Vector3(0, 0, -PADDLE_Z)
	player_target = Vector2.ZERO
	history.clear()
	_update_status()

func _update_status() -> void:
	score_label.text = "VOCÊ   %d     :     %d   CPU" % [score.x, score.y]
	if paused:
		status_label.text = "PAUSADO  ·  Esc para continuar"
	elif finished:
		status_label.text = ("Você venceu!" if score.x >= WIN_SCORE else "A CPU venceu.") + "  ·  R para jogar novamente"
	elif not active:
		status_label.text = "Primeiro a 7  ·  Clique ou Espaço para sacar"
	else:
		status_label.text = ""

func _serve() -> void:
	if active or paused or finished or serve_delay > 0:
		return
	position_3d = Vector3.ZERO
	velocity = Vector3(randf_range(-2.8, 2.8), randf_range(-2.1, 2.1), serve_direction * 8.2)
	active = true
	spin = Vector3.ZERO
	flight_accumulator = 0.0
	history.clear()
	_update_status()

func _process(delta: float) -> void:
	_audio()
	if not paused:
		var dt := clampf(delta, 0.000001, 0.05)
		var old_player := Vector2(player.position.x, player.position.y)
		var old_opponent := Vector2(opponent.position.x, opponent.position.y)
		serve_delay = maxf(0, serve_delay - dt)
		player.position.x = move_toward(player.position.x, player_target.x, 32 * dt)
		player.position.y = move_toward(player.position.y, player_target.y, 32 * dt)
		_move_ai(dt)
		# Velocidade real da raquete, incluindo limites da arena; sem efeito residual.
		player_motion = (Vector2(player.position.x, player.position.y) - old_player) / dt
		opponent_motion = (Vector2(opponent.position.x, opponent.position.y) - old_opponent) / dt
		if active:
			flight_accumulator += dt
			while flight_accumulator >= Flight.STEP and active:
				flight_accumulator -= Flight.STEP
				_step_ball(Flight.STEP)
			history.push_front(position_3d)
			if history.size() > trail.size() * 2:
				history.pop_back()
	ball.position = position_3d
	floor_shadow.position = Vector3(position_3d.x, -3.97, position_3d.z)
	side_shadow.position = Vector3(5.98, position_3d.y, position_3d.z)
	for i in range(trail.size()):
		trail[i].visible = active and history.size() > i * 2
		if trail[i].visible:
			trail[i].position = history[i * 2]
	landing.visible = landing_help_enabled and active and velocity.z > 0
	if landing.visible:
		var arrival := Flight.new(position_3d, velocity, spin).predict(PADDLE_Z - RADIUS - 0.07)
		landing.position = Vector3(arrival.x, arrival.y, PADDLE_Z - 0.15)
	spin_label.text = "EFEITO  %d%%" % int(round(spin.length() / Flight.MAX_SPIN * 100))
	depth_bar.value = (position_3d.z + END_Z) / (2 * END_Z) * 100
	depth_label.text = "CPU  /  FUNDO     ← BOLA AFASTANDO" if velocity.z < 0 and active else "BOLA APROXIMANDO →     VOCÊ  /  FRENTE"
	if not active:
		depth_label.text = "Mova a raquete no impacto para dar efeito lateral ou vertical  ·  H: ajuda de chegada"

func _move_ai(dt: float) -> void:
	ai_clock -= dt
	if ai_clock <= 0:
		ai_clock = 0.18
		ai_target = Vector2.ZERO
		if active and velocity.z < 0:
			var arrival := Flight.new(position_3d, velocity, spin).predict(-PADDLE_Z + RADIUS + 0.07)
			ai_target = Vector2(arrival.x, arrival.y)
			ai_target += Vector2(randf_range(-0.55, 0.55), randf_range(-0.45, 0.45))
		ai_target.x = clampf(ai_target.x, -HALF_W + PAD.x, HALF_W - PAD.x)
		ai_target.y = clampf(ai_target.y, -HALF_H + PAD.y, HALF_H - PAD.y)
	var point := Vector2(opponent.position.x, opponent.position.y).move_toward(ai_target, 4.6 * dt)
	opponent.position.x = point.x
	opponent.position.y = point.y

func _step_ball(dt: float) -> void:
	var previous := position_3d
	var flight := Flight.new(position_3d, velocity, spin)
	var walls := flight.advance(dt)
	position_3d = flight.position
	velocity = flight.velocity
	spin = flight.spin
	if walls != 0:
		_tone(280 if (walls & 1) != 0 else 340)
	if spin.length_squared() > 0.0001:
		ball.rotate(spin.normalized(), spin.length() * dt)
	var front := PADDLE_Z - RADIUS - 0.07
	if velocity.z > 0 and previous.z <= front and position_3d.z >= front:
		var after_step := position_3d
		position_3d = previous.lerp(position_3d, (front - previous.z) / (position_3d.z - previous.z))
		_hit_paddle(player, front, -1)
		if velocity.z > 0:
			position_3d = after_step
	elif velocity.z < 0 and previous.z >= -front and position_3d.z <= -front:
		var after_step := position_3d
		position_3d = previous.lerp(position_3d, (-front - previous.z) / (position_3d.z - previous.z))
		_hit_paddle(opponent, -front, 1)
		if velocity.z < 0:
			position_3d = after_step
	if absf(position_3d.z) > END_Z + RADIUS:
		if position_3d.z > 0:
			score.y += 1
			serve_direction = 1
		else:
			score.x += 1
			serve_direction = -1
		active = false
		finished = score.x >= WIN_SCORE or score.y >= WIN_SCORE
		position_3d = Vector3.ZERO
		velocity = Vector3.ZERO
		spin = Vector3.ZERO
		flight_accumulator = 0.0
		serve_delay = 0.45
		_tone(150)
		_update_status()

func _hit_paddle(paddle: Node3D, plane: float, direction: float) -> void:
	var offset := Vector2(position_3d.x - paddle.position.x, position_3d.y - paddle.position.y)
	# Colisão círculo/retângulo evita rebater fora dos cantos da raquete.
	var nearest := Vector2(clampf(offset.x, -PAD.x, PAD.x), clampf(offset.y, -PAD.y, PAD.y))
	if offset.distance_squared_to(nearest) > RADIUS * RADIUS:
		return
	position_3d.z = plane
	var speed := minf(velocity.length() * 1.065, Flight.MAX_SPEED)
	velocity = Vector3(offset.x / PAD.x * 0.85, offset.y / PAD.y * 0.8, direction).normalized() * speed
	# Cada defesa substitui o efeito: raquete parada neutraliza a rotação.
	var gesture := player_motion if paddle == player else opponent_motion
	spin = Flight.spin_from_gesture(gesture, direction)
	if paddle == player:
		spin = (spin * spin_sensitivity).limit_length(Flight.MAX_SPIN)
	_tone(620 if direction < 0 else 460)
