# arrow.gd
# Area2D-based projectile.
# Travels at fixed velocity, detects hits via body_entered.
# Has two hitboxes: upper (headshot) and lower (body shot).

class_name Arrow
extends Area2D

# ─── EXPORTS ───────────────────────────────────────────────────────────────
@export var base_speed: float = 600.0

# ─── NODES ────────────────────────────────────────────────────────────────
@onready var sprite: Sprite2D = $Sprite2D
@onready var headshot_zone: Area2D = $HeadshotZone
@onready var body_zone: Area2D = $BodyZone
@onready var lifetime_timer: Timer = $LifetimeTimer

# ─── SETUP STATE ──────────────────────────────────────────────────────────
var direction: int = 1
var damage: int = 2
var is_point_blank: bool = false
var velocity_vec: Vector2 = Vector2.ZERO
var has_hit: bool = false

# ─── SETUP ────────────────────────────────────────────────────────────────
func setup(dir: int, dmg: int, pb: bool = false) -> void:
	direction = dir
	damage = dmg
	is_point_blank = pb
	velocity_vec = Vector2(base_speed * direction, 0.0)
	sprite.flip_h = (direction == -1)

	if direction == -1:
		scale.x = -1.0

	lifetime_timer.timeout.connect(_on_lifetime_expired)
	lifetime_timer.start()

	body_entered.connect(_on_body_entered)
	headshot_zone.body_entered.connect(_on_headshot_body_entered)

# ─── PROCESS ──────────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	if has_hit:
		return
	global_position += velocity_vec * delta

# ─── HIT DETECTION ────────────────────────────────────────────────────────
func _on_headshot_body_entered(body: Node) -> void:
	if has_hit:
		return
	if not body.is_in_group("enemies"):
		return
	_resolve_hit(body, true)

func _on_body_entered(body: Node) -> void:
	if has_hit:
		return

	if body.is_in_group("walls"):
		_hit_wall()
		return

	if body.is_in_group("enemies"):
		_resolve_hit(body, false)

# ─── RESOLVE HIT ──────────────────────────────────────────────────────────
func _resolve_hit(enemy: Node, headshot: bool) -> void:
	has_hit = true
	velocity_vec = Vector2.ZERO

	if headshot:
		if enemy.has_method("receive_hit"):
			enemy.receive_hit(999, true)
		emit_signal("arrow_hit", enemy, true, false)
		queue_free()
		return

	if enemy.has_method("receive_hit"):
		enemy.receive_hit(damage, false)

	emit_signal("arrow_hit", enemy, false, is_point_blank)
	queue_free()

# ─── WALL HIT ─────────────────────────────────────────────────────────────
func _hit_wall() -> void:
	has_hit = true
	velocity_vec = Vector2.ZERO
	emit_signal("arrow_hit_wall")
	await get_tree().create_timer(0.4).timeout
	queue_free()

# ─── LIFETIME ─────────────────────────────────────────────────────────────
func _on_lifetime_expired() -> void:
	queue_free()

# ─── SIGNALS ──────────────────────────────────────────────────────────────
signal arrow_hit(enemy: Node, is_headshot: bool, is_point_blank: bool)
signal arrow_hit_wall
