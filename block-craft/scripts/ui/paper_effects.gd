class_name PaperEffects
extends Node2D
## Cleared cells fold into paper planes and fly away; big moves add confetti.
## All bits are drawn by this one node, and it sleeps when nothing is moving.

const FOLD_TIME := 0.16
const FLY_TIME := 0.95
const CONFETTI_TIME := 1.5
const CONFETTI_COUNT := 36
## With more cells than this, only every second one becomes a plane.
const MANY_CELLS := 24
const GRAVITY := 900.0


class Bit:
	extends RefCounted
	var pos: Vector2
	var velocity: Vector2
	var angle: float
	var spin: float
	var size: float
	var color: int
	## Negative while waiting to start.
	var age: float
	var life: float
	var is_confetti: bool
	var becomes_plane: bool


var _bits: Array[Bit] = []


func _ready() -> void:
	set_process(false)


func clear_all() -> void:
	_bits.clear()
	set_process(false)
	queue_redraw()


## cleared: cell -> color index. center: where the last piece landed; the
## folding spreads out from there.
func play_clear(cleared: Dictionary, board_pos: Vector2, cell: float, center: Vector2) -> void:
	var count := 0
	for at: Vector2i in cleared:
		var bit := Bit.new()
		bit.pos = board_pos + (Vector2(at) + Vector2(0.5, 0.5)) * cell
		bit.angle = -PI / 2.0 + randf_range(-1.1, 1.1)
		bit.velocity = Vector2.from_angle(bit.angle) * randf_range(350.0, 550.0)
		bit.spin = randf_range(-1.2, 1.2)
		bit.size = cell
		bit.color = cleared[at]
		bit.age = -bit.pos.distance_to(center) / cell * 0.03
		bit.becomes_plane = cleared.size() <= MANY_CELLS or count % 2 == 0
		bit.life = FOLD_TIME + (FLY_TIME if bit.becomes_plane else 0.0)
		_bits.append(bit)
		count += 1
	set_process(true)


func play_confetti(center: Vector2) -> void:
	for i in CONFETTI_COUNT:
		var bit := Bit.new()
		bit.is_confetti = true
		bit.pos = center
		bit.velocity = Vector2.from_angle(-PI / 2.0 + randf_range(-1.0, 1.0)) * randf_range(350.0, 950.0)
		bit.angle = randf() * TAU
		bit.spin = randf_range(-9.0, 9.0)
		bit.size = randf_range(12.0, 20.0)
		bit.color = i % Paper.theme.pieces.size()
		bit.life = CONFETTI_TIME
		_bits.append(bit)
	set_process(true)


func _process(delta: float) -> void:
	var alive: Array[Bit] = []
	for bit: Bit in _bits:
		bit.age += delta
		if bit.age >= bit.life:
			continue
		alive.append(bit)
		if bit.is_confetti:
			bit.velocity.y += GRAVITY * delta
			bit.velocity *= 1.0 - 0.9 * delta
			bit.angle += bit.spin * delta
			bit.pos += bit.velocity * delta
		elif bit.age > FOLD_TIME:
			# Planes speed up and follow a gentle curve.
			bit.angle += bit.spin * delta
			bit.velocity = Vector2.from_angle(bit.angle) * (bit.velocity.length() + 900.0 * delta)
			bit.pos += bit.velocity * delta
	_bits = alive
	if _bits.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	for bit: Bit in _bits:
		if bit.is_confetti:
			continue
		if bit.age < FOLD_TIME:
			# Fold: the square closes along its diagonal.
			var fold := clampf(bit.age / FOLD_TIME, 0.0, 1.0)
			draw_set_transform(bit.pos, 0.0, Vector2.ONE * (1.0 - 0.6 * fold))
			Paper.draw_square(self, Vector2.ONE * -bit.size / 2.0, bit.size, bit.color)
		else:
			var fly := (bit.age - FOLD_TIME) / FLY_TIME
			draw_set_transform(bit.pos, bit.angle, Vector2.ONE * lerpf(0.55, 0.95, minf(fly * 5.0, 1.0)))
			draw_texture_rect(Paper.theme.plane, Rect2(Vector2.ONE * -bit.size / 2.0, Vector2.ONE * bit.size),
				false, Color(Paper.theme.pieces[bit.color], minf(1.0, (1.0 - fly) * 3.0)))
	for bit: Bit in _bits:
		if bit.is_confetti:
			draw_set_transform(bit.pos, bit.angle, Vector2(1.0, cos(bit.age * 9.0 + bit.spin)))
			draw_rect(Rect2(-bit.size / 2.0, -bit.size / 3.0, bit.size, bit.size / 1.5),
				Color(Paper.theme.pieces[bit.color], minf(1.0, (bit.life - bit.age) * 2.5)))
	draw_set_transform(Vector2.ZERO)
