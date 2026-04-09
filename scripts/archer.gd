# archer.gd
# Extends Player. Owns all Archer-specific logic:
# draw/release shot, quick shot, arrow count, point blank penalty.

class_name Archer
extends Player

# ─── EXPORTS ───────────────────────────────────────────────────────────────
@export var arrow_scene: PackedScene
@export var arrow_spawn_point: Node2D
@export var max_arrows: int = 10
@export var draw_time: float = 0.4
@export var quick_shot_cooldown: float = 0.8
@export var point_blank_range: float = 48.0
@export var point_blank_damage_mult: float = 0.4

# ─── ARROW STATE ──────────────────────────────────────────────────────────
var arrows: int = 10

# ─── DRAW STATE ───────────────────────────────────────────────────────────
enum DrawState { IDLE, DRAWING, DRAWN, FIRING }
var draw_state: DrawState = DrawState.IDLE
var draw_timer: float = 0.0
var is_drawing: bool = false

# ─── QUICK SHOT ───────────────────────────────────────────────────────────
var quick_shot_timer: float = 0.0

# ─── READY ────────────────────────────────────────────────────────────────
func _ready_subclass() -> void:
	arrows = max_arrows

# ─── ATTACK INPUT (overrides base) ────────────────────────────────────────
func _process_attack_input() -> void:
	if is_hidden or is_dead:
		return

	if Input.is_action_just_pressed("special") and quick_shot_timer <= 0.0 and arrows > 0:
		_fire_quick_shot()
		return

	if Input.is_action_just_pressed("attack") and arrows > 0:
		_begin_draw()

	if is_drawing:
		if Input.is_action_pressed("attack"):
			_continue_draw(get_physics_process_delta_time())
		elif Input.is_action_just_released("attack"):
			_release_shot()

# ─── DRAW / RELEASE ───────────────────────────────────────────────────────
func _begin_draw() -> void:
	if draw_state != DrawState.IDLE:
		return
	is_drawing = true
	draw_state = DrawState.DRAWING
	draw_timer = 0.0
	state = State.ATTACK
	anim.play("ATK_Begin")

func _continue_draw(delta: float) -> void:
	draw_timer += delta
	if draw_state == DrawState.DRAWING and draw_timer >= draw_time:
		draw_state = DrawState.DRAWN
		anim.play("ATK_Full")

func _release_shot() -> void:
	if draw_state == DrawState.IDLE:
		return

	var is_full_draw: bool = (draw_state == DrawState.DRAWN)
	is_drawing = false
	draw_state = DrawState.FIRING
	anim.play("ATK_Execute")

	var pb_penalty: bool = _is_point_blank()
	_spawn_arrow(is_full_draw, pb_penalty)

	arrows -= 1
	emit_signal("arrow_count_changed", arrows)

	await anim.animation_finished
	draw_state = DrawState.IDLE
	state = State.IDLE

# ─── QUICK SHOT ───────────────────────────────────────────────────────────
func _fire_quick_shot() -> void:
	arrows -= 1
	quick_shot_timer = quick_shot_cooldown
	emit_signal("arrow_count_changed", arrows)

	var pb_penalty: bool = _is_point_blank()
	_spawn_arrow(false, pb_penalty, true)

	anim.play("ATK_Execute")
	await anim.animation_finished
	if state == State.ATTACK:
		state = State.IDLE

# ─── ARROW SPAWN ──────────────────────────────────────────────────────────
func _spawn_arrow(full_draw: bool, point_blank: bool, quick: bool = false) -> void:
	if arrow_scene == null:
		push_error("Archer: arrow_scene not assigned.")
		return

	var arrow: Arrow = arrow_scene.instantiate()
	get_tree().current_scene.add_child(arrow)
	arrow.global_position = arrow_spawn_point.global_position

	var dmg: int
	if quick:
		dmg = 1
	elif point_blank:
		dmg = 1
	elif full_draw:
		dmg = 3
	else:
		dmg = 2

	arrow.setup(facing, dmg, point_blank)

signal arrow_count_changed(remaining: int)

# ─── ARROW PICKUP ─────────────────────────────────────────────────────────
func pickup_arrows(amount: int) -> void:
	arrows = min(arrows + amount, max_arrows)
	emit_signal("arrow_count_changed", arrows)

# ─── POINT BLANK ──────────────────────────────────────────────────────────
func _is_point_blank() -> bool:
	for body in get_tree().get_nodes_in_group("enemies"):
		if global_position.distance_to(body.global_position) <= point_blank_range:
			return true
	return false

# ─── TIMERS ───────────────────────────────────────────────────────────────
func _tick_timers(delta: float) -> void:
	super._tick_timers(delta)
	if quick_shot_timer > 0.0:
		quick_shot_timer -= delta

# ─── ANIMATION ────────────────────────────────────────────────────────────
func _update_animation() -> void:
	if is_dead:
		return
	match state:
		State.IDLE:
			if draw_state == DrawState.IDLE:
				anim.play("Idle")
		State.MOVE:
			anim.play("Move")
		State.SLIDE:
			anim.play("Move")
		State.HIDE:
			anim.play("Idle")
		State.ATTACK:
			pass
