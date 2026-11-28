extends RefCounted
## Dinâmica arcade compartilhada pelo voo, previsão e CPU.
const STEP := 0.004
const X_LIMIT := 5.76
const Y_LIMIT := 3.76
const MAX_SPEED := 19.0
const MAX_SPIN := 18.0
const MAGNUS := 0.065
const SPIN_DECAY := 0.38
const WALL_SPIN_RETAIN := 0.8
const MIN_FORWARD_RATIO := 0.42

var position: Vector3
var velocity: Vector3
var spin: Vector3

func _init(at: Vector3, motion: Vector3, rotation_speed: Vector3) -> void:
	position = at
	velocity = motion
	spin = rotation_speed.limit_length(MAX_SPIN)

static func spin_from_gesture(gesture: Vector2, direction: float) -> Vector3:
	# O eixo de rotação faz omega × velocidade curvar no sentido do gesto.
	var swipe := gesture.limit_length(24.0)
	return (Vector3(-swipe.y, swipe.x, 0) * direction * 0.72).limit_length(MAX_SPIN)

func advance(dt: float) -> int:
	var speed := minf(velocity.length(), MAX_SPEED)
	if speed < 0.0001:
		return 0
	var direction := 1.0 if velocity.z >= 0 else -1.0
	spin *= exp(-SPIN_DECAY * dt)
	velocity = (velocity + spin.cross(velocity) * MAGNUS * dt).normalized() * speed
	# Mantém avanço em profundidade, mesmo com efeito máximo: sem órbitas/presas.
	if velocity.z * direction < speed * MIN_FORWARD_RATIO:
		var sideways := Vector2(velocity.x, velocity.y).normalized()
		sideways *= speed * sqrt(1.0 - MIN_FORWARD_RATIO * MIN_FORWARD_RATIO)
		velocity = Vector3(sideways.x, sideways.y, direction * speed * MIN_FORWARD_RATIO)
	position += velocity * dt
	var walls := 0
	if absf(position.x) > X_LIMIT:
		position.x = signf(position.x) * (2.0 * X_LIMIT - absf(position.x))
		velocity.x = -velocity.x
		# Rotação é vetor axial: espelha junto com o ricochete e perde intensidade.
		spin = Vector3(spin.x, -spin.y, -spin.z) * WALL_SPIN_RETAIN
		walls |= 1
	if absf(position.y) > Y_LIMIT:
		position.y = signf(position.y) * (2.0 * Y_LIMIT - absf(position.y))
		velocity.y = -velocity.y
		spin = Vector3(-spin.x, spin.y, -spin.z) * WALL_SPIN_RETAIN
		walls |= 2
	return walls

func predict(target_z: float) -> Vector3:
	# Usa cópia: consultar a chegada nunca altera o estado do jogo.
	var probe = get_script().new(position, velocity, spin)
	if (target_z - position.z) * velocity.z <= 0:
		return Vector3(position.x, position.y, target_z)
	for i in range(4096):
		var previous: Vector3 = probe.position
		probe.advance(STEP)
		if (target_z - previous.z) * (target_z - probe.position.z) <= 0:
			var fraction: float = (target_z - previous.z) / (probe.position.z - previous.z)
			return previous.lerp(probe.position, fraction)
	return Vector3(probe.position.x, probe.position.y, target_z)
