# player.gd
# Base class for all player characters.
# Handles: movement, slide, hide, room transition, combo tracker.
# Attack logic is NOT here — subclasses own that.

class_name Player
extends CharacterBody2D


# ─── EXPORTS ───────────────────────────────────────────────────────────────
@export var move_speed: float = 220.0
@export var slide_speed: float = 380.0
@export var slide_duration: float = 0.35
@export var slide_cooldown: float = 0.6
@export var combo_reset_time: float = 2.0

# ─── NODES (assign in scene) ───────────────────────────────────────────────
@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var hide_detector: Area2D = $HideDetector
@onready var door_detector: Area2D = $DoorDetector

# ─── STATE ────────────────────────────────────────────────────────────────
enum State { IDLE, MOVE, SLIDE, HIDE, ATTACK, DEAD }
var state: State = State.IDLE

var facing: int = 1
var is_dead: bool = false

# Slide internals
var slide_timer: float = 0.0
var slide_cooldown_timer: float = 0.0
var slide_direction: int = 1

# Hide internals
var near_cover: bool = false
var is_hidden: bool = false

# Combo
var combo: int = 0
var combo_timer: float = 0.0

# ─── GRAVITY ──────────────────────────────────────────────────────────────
const GRAVITY: float = 980.0

# ─── READY ────────────────────────────────────────────────────────────────
func _ready() -> void:
	hide_detector.body_entered.connect(_on_cover_entered)
	hide_detector.body_exited.connect(_on_cover_exited)
	_ready_subclass()

func _ready_subclass() -> void:
	pass

# ─── PHYSICS PROCESS ──────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	if is_dead:
		return

	_apply_gravity(delta)
	_tick_timers(delta)

	match state:
		State.IDLE, State.MOVE:
			_process_movement(delta)
			_check_slide_input()
			_check_hide_input()
			_check_door_input()
			_process_attack_input()
		State.SLIDE:
			_process_slide(delta)
		State.HIDE:
			_check_hide_exit()
		State.ATTACK:
			_process_attack_input()

	move_and_slide()
	_update_animation()

# ─── GRAVITY ──────────────────────────────────────────────────────────────
func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	else:
		velocity.y = 0.0

# ─── TIMERS ───────────────────────────────────────────────────────────────
func _tick_timers(delta: float) -> void:
	if slide_cooldown_timer > 0.0:
		slide_cooldown_timer -= delta
	if slide_timer > 0.0:
		slide_timer -= delta
		if slide_timer <= 0.0:
			_end_slide()

	if combo > 0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo = 0
			combo_timer = 0.0
			_on_combo_reset()

# ─── MOVEMENT ─────────────────────────────────────────────────────────────
func _process_movement(delta: float) -> void:
	var dir: int = 0
	if Input.is_action_pressed("move_left"):
		dir = -1
	elif Input.is_action_pressed("move_right"):
		dir = 1

	velocity.x = dir * move_speed

	if dir != 0:
		facing = dir
		anim.flip_h = (facing == -1)
		state = State.MOVE
	else:
		velocity.x = 0.0
		if state == State.MOVE:
			state = State.IDLE

# ─── SLIDE ────────────────────────────────────────────────────────────────
func _check_slide_input() -> void:
	if Input.is_action_pressed("slide") and velocity.x != 0.0 and slide_cooldown_timer <= 0.0:
		_begin_slide()

func _begin_slide() -> void:
	state = State.SLIDE
	slide_direction = facing
	slide_timer = slide_duration
	slide_cooldown_timer = slide_cooldown
	_on_slide_begin()

func _process_slide(_delta: float) -> void:
	velocity.x = slide_direction * slide_speed

func _end_slide() -> void:
	state = State.IDLE
	velocity.x = 0.0
	_on_slide_end()

func _on_slide_begin() -> void:
	pass

func _on_slide_end() -> void:
	pass

func apply_slide_to_enemy(enemy: Node) -> void:
	if state == State.SLIDE and enemy.has_method("receive_slide"):
		enemy.receive_slide()

# ─── HIDE ─────────────────────────────────────────────────────────────────
func _check_hide_input() -> void:
	if near_cover and Input.is_action_just_pressed("hide"):
		_enter_hide()

func _enter_hide() -> void:
	is_hidden = true
	state = State.HIDE
	velocity.x = 0.0
	anim.modulate.a = 0.35
	_on_hide_enter()

func _check_hide_exit() -> void:
	if Input.is_action_just_pressed("hide") or Input.is_action_just_pressed("move_left") \
			or Input.is_action_just_pressed("move_right"):
		_exit_hide()

func _exit_hide() -> void:
	is_hidden = false
	state = State.IDLE
	anim.modulate.a = 1.0
	_on_hide_exit()

func _on_hide_enter() -> void:
	pass

func _on_hide_exit() -> void:
	pass

func _on_cover_entered(_body: Node) -> void:
	near_cover = true

func _on_cover_exited(_body: Node) -> void:
	near_cover = false
	if is_hidden:
		_exit_hide()

# ─── DOOR / ROOM TRANSITION ───────────────────────────────────────────────
func _check_door_input() -> void:
	if Input.is_action_just_pressed("enter_door") and _is_at_door():
		_transition_room()

func _is_at_door() -> bool:
	for body in door_detector.get_overlapping_bodies():
		if body.is_in_group("door"):
			return true
	return false

func _transition_room() -> void:
	emit_signal("room_transition_requested")

signal room_transition_requested

# ─── COMBO ────────────────────────────────────────────────────────────────
func register_kill(is_bonus: bool = false) -> void:
	var ticks: int = 2 if is_bonus else 1
	combo += ticks
	combo_timer = combo_reset_time
	_on_combo_updated(combo)

func _on_combo_updated(_current: int) -> void:
	pass

func _on_combo_reset() -> void:
	pass

# ─── DEATH ────────────────────────────────────────────────────────────────
func die() -> void:
	if is_dead:
		return
	is_dead = true
	state = State.DEAD
	velocity = Vector2.ZERO
	anim.play("Dead")
	emit_signal("player_died")

signal player_died

# ─── ATTACK (subclass interface) ──────────────────────────────────────────
func _process_attack_input() -> void:
	pass

func _update_animation() -> void:
	pass
