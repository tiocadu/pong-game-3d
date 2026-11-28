extends SceneTree
## Execute: Godot --headless --path . --script res://tests/smoke.gd
const Flight = preload("res://scripts/flight.gd")
var game
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
		return
	checks += 1

func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game._serve()
	_check(game.active and game.velocity.z > 0, "Saque inicial")
	game.position_3d = Vector3(5.75, 0, 0)
	game.velocity = Vector3(5, 0, 1)
	game._step_ball(0.004)
	_check(game.velocity.x < 0, "Rebate lateral")
	game.position_3d = Vector3(0, 3.75, 0)
	game.velocity = Vector3(0, 5, 1)
	game._step_ball(0.004)
	_check(game.velocity.y < 0, "Rebate no teto")
	game.position_3d = Vector3(0, -3.75, 0)
	game.velocity = Vector3(0, -5, 1)
	game._step_ball(0.004)
	_check(game.velocity.y > 0, "Rebate no chão")
	game.position_3d = Vector3(0, 0, 7.68)
	game.velocity = Vector3(0, 0, 10)
	game._step_ball(0.004)
	_check(game.velocity.z < 0, "Raquete próxima")
	game.position_3d = Vector3(0, 0, -7.68)
	game.velocity = Vector3(0, 0, -10)
	game._step_ball(0.004)
	_check(game.velocity.z > 0, "Raquete distante")
	game.position_3d = Vector3(5, 3, 7.68)
	game.velocity = Vector3(0, 0, 10)
	game._step_ball(0.004)
	_check(game.velocity.z > 0, "Erro de defesa não rebate")
	game.position_3d = Vector3(5, 3, 10.23)
	game._step_ball(0.004)
	_check(game.score.y == 1 and not game.active, "Ponto da CPU")
	game.score.x = 6
	game.active = true
	game.position_3d = Vector3(5, 3, -10.23)
	game.velocity = Vector3(0, 0, -10)
	game._step_ball(0.004)
	_check(game.finished and game.score.x == 7, "Vitória em sete pontos")
	game._reset_match()
	_check(game.score == Vector2i.ZERO and not game.finished, "Reinício")
	game.paused = true
	game._serve()
	_check(not game.active, "Pausa bloqueia saque")
	_check_spin()
	_check_spin_sensitivity()
	print("%d verificações aprovadas; %d falhas" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check_spin() -> void:
	var straight := Flight.new(Vector3.ZERO, Vector3(0, 0, -10), Vector3.ZERO)
	for i in range(100):
		straight.advance(Flight.STEP)
	_check(straight.position.distance_to(Vector3(0, 0, -4)) < 0.001, "Sem spin: voo reto")
	for direction in [-1.0, 1.0]:
		for gesture in [Vector2(12, 0), Vector2(-12, 0), Vector2(0, 12), Vector2(0, -12)]:
			var curved := Flight.new(Vector3.ZERO, Vector3(0, 0, direction * 10), Flight.spin_from_gesture(gesture, direction))
			var initial_spin := curved.spin.length()
			for i in range(100):
				curved.advance(Flight.STEP)
			_check(Vector2(curved.position.x, curved.position.y).dot(gesture) > 1.0, "Gesto curva no sentido correto nos dois lados")
			_check(curved.spin.length() < initial_spin, "Efeito decai durante voo")
	var wall := Flight.new(Vector3(5.75, 0, 0), Vector3(5, 0, 10), Vector3(0, 8, 0))
	var wall_flags := wall.advance(Flight.STEP)
	_check((wall_flags & 1) != 0 and wall.velocity.x < 0 and wall.spin.y < 0 and wall.spin.length() < 6.4, "Parede espelha e amortece spin")
	var rng := RandomNumberGenerator.new()
	rng.seed = 314159
	var stable := true
	var predictions_match := true
	for trial in range(80):
		var direction := -1.0 if trial % 2 == 0 else 1.0
		var start := Vector3(rng.randf_range(-5, 5), rng.randf_range(-3, 3), -direction * 7.69)
		var motion := Vector3(rng.randf_range(-8, 8), rng.randf_range(-6, 6), direction * 10).normalized() * rng.randf_range(8.2, 19)
		var effect := Flight.spin_from_gesture(Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40)), direction)
		var flight := Flight.new(start, motion, effect)
		var predicted := flight.predict(direction * 7.69)
		_check(flight.position == start and flight.velocity == motion, "Previsão não altera voo")
		var arrived := false
		for step in range(2000):
			var before := flight.position
			flight.advance(Flight.STEP)
			stable = stable and flight.position.is_finite() and flight.velocity.is_finite()
			stable = stable and absf(flight.position.x) <= Flight.X_LIMIT + 0.001 and absf(flight.position.y) <= Flight.Y_LIMIT + 0.001
			stable = stable and flight.velocity.length() <= Flight.MAX_SPEED + 0.001 and flight.spin.length() <= Flight.MAX_SPIN + 0.001
			stable = stable and flight.velocity.z * direction >= flight.velocity.length() * Flight.MIN_FORWARD_RATIO - 0.001
			if flight.position.z * direction >= 7.69:
				var fraction := (direction * 7.69 - before.z) / (flight.position.z - before.z)
				predictions_match = predictions_match and before.lerp(flight.position, fraction).distance_to(predicted) < 0.001
				arrived = true
				break
		stable = stable and arrived
	_check(stable, "80 voos curvos: limites, valores finitos e chegada sem prender")
	_check(predictions_match, "80 previsões coincidem com voo e ricochetes")
	game._reset_match()
	game.position_3d = Vector3(0, 0, 7.69)
	game.velocity = Vector3(0, 0, 10)
	game.player_motion = Vector2(12, 0)
	game._hit_paddle(game.player, 7.69, -1)
	_check(game.spin.y < 0, "Impacto transfere gesto real da raquete")
	game.player_motion = Vector2.ZERO
	game.velocity = Vector3(0, 0, 10)
	game._hit_paddle(game.player, 7.69, -1)
	_check(game.spin == Vector3.ZERO, "Raquete parada neutraliza efeito")
	game.spin = Vector3(2, 3, 0)
	game._reset_match()
	_check(game.spin == Vector3.ZERO, "Reinício limpa spin")
	game.active = true
	game.velocity = Vector3(0, 0, 10)
	game._set_landing_help(false)
	_check(not game.landing.visible, "Ajuda desligada continua ocultando marcador")
	game._set_landing_help(true)
	_check(game.landing.visible, "Ajuda ligada continua exibindo marcador")

func _check_spin_sensitivity() -> void:
	game._reset_match()
	game._set_spin_sensitivity(1.0)
	game.position_3d = Vector3(0, 0, 7.69)
	game.player_motion = Vector2(6, 0)
	game.velocity = Vector3(0, 0, 10)
	game._hit_paddle(game.player, 7.69, -1)
	var original: Vector3 = Flight.spin_from_gesture(Vector2(6, 0), -1)
	_check(game.spin == original, "Sensibilidade 1× preserva efeito original")
	game._set_spin_sensitivity(0.25)
	game._hit_paddle(game.player, 7.69, -1)
	_check(game.spin.is_equal_approx(original * 0.25), "Sensibilidade fraca reduz transferência")
	game._set_spin_sensitivity(2.0)
	game._hit_paddle(game.player, 7.69, -1)
	_check(game.spin.is_equal_approx(original * 2.0), "Sensibilidade forte amplia transferência")
	game.player_motion = Vector2(32, 32)
	game._hit_paddle(game.player, 7.69, -1)
	_check(game.spin.length() <= Flight.MAX_SPIN + 0.001, "Multiplicador respeita limite de estabilidade")
	game.position_3d = Vector3(0, 0, -7.69)
	game.opponent_motion = Vector2(3, 2)
	game._hit_paddle(game.opponent, -7.69, 1)
	_check(game.spin == Flight.spin_from_gesture(Vector2(3, 2), 1), "Sensibilidade do jogador não altera CPU")
	game._reset_match()
	_check(game.spin_sensitivity == 2.0, "Reiniciar preserva sensibilidade")
	game.player_target = Vector2(3, 2)
	game._begin_spin_adjustment()
	var event := InputEventMouseMotion.new()
	event.position = Vector2(1200, 700)
	game._unhandled_input(event)
	_check(game.player_target == Vector2.ZERO, "Arrastar slider bloqueia movimento acidental")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	game._unhandled_input(click)
	_check(not game.active, "Arrastar slider não saca")
	game._end_spin_adjustment(false)
	game._set_spin_sensitivity(1.0)
