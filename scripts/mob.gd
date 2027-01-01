class_name EmbervaleMob
extends CharacterBody3D

signal died(mob: EmbervaleMob)
signal damaged(mob: EmbervaleMob, amount: float)

const GRAVITY := 18.0

var kind: String = "thornback_boar"
var display_name: String = "Thornback Boar"
var level: int = 1
var max_health: float = 90.0
var health: float = 90.0
var damage: float = 7.0
var xp_reward: int = 25
var gold_min: int = 1
var gold_max: int = 4
var loot_item: String = "Boar Hide"
var aggro_range: float = 11.0
var attack_range: float = 2.4
var attack_cooldown: float = 1.8
var speed: float = 3.4
var body_color: Color = Color(0.45, 0.3, 0.2)
var body_scale: float = 1.0

var home_position: Vector3
var target: Node3D = null
var _attack_timer: float = 0.0
var _wander_timer: float = 0.0
var _wander_target: Vector3
var _label: Label3D
var _body: MeshInstance3D
var _respawn_timer: float = -1.0
var _dead: bool = false

func setup(config: Dictionary) -> void:
	kind = String(config.get("kind", kind))
	display_name = String(config.get("display_name", display_name))
	level = int(config.get("level", level))
	max_health = float(config.get("max_health", max_health))
	health = max_health
	damage = float(config.get("damage", damage))
	xp_reward = int(config.get("xp_reward", xp_reward))
	gold_min = int(config.get("gold_min", gold_min))
	gold_max = int(config.get("gold_max", gold_max))
	loot_item = String(config.get("loot_item", loot_item))
	body_color = config.get("body_color", body_color)
	body_scale = float(config.get("body_scale", body_scale))
	speed = float(config.get("speed", speed))

func _ready() -> void:
	home_position = global_position
	_wander_target = home_position
	_build_body()
	_refresh_label()

func _build_body() -> void:
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.5 * body_scale
	capsule.height = 1.5 * body_scale
	collision.shape = capsule
	collision.position.y = 0.8 * body_scale
	add_child(collision)

	_body = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.65 * body_scale
	sphere.height = 1.1 * body_scale
	sphere.radial_segments = 16
	sphere.rings = 8
	_body.mesh = sphere
	_body.scale = Vector3(1.0, 0.85, 1.35)
	_body.position.y = 0.75 * body_scale
	var material := StandardMaterial3D.new()
	material.albedo_color = body_color
	material.roughness = 0.95
	_body.material_override = material
	add_child(_body)

	# Head block at the front (-Z).
	var head := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.55, 0.5, 0.6) * body_scale
	head.mesh = box
	head.position = Vector3(0.0, 0.85 * body_scale, -0.85 * body_scale)
	head.material_override = material
	add_child(head)

	_label = Label3D.new()
	_label.position.y = 2.0 * body_scale
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 44
	_label.modulate = Color(1.0, 0.75, 0.65)
	_label.outline_size = 8
	add_child(_label)

func _refresh_label() -> void:
	if _label != null:
		_label.text = "%s  Lv %d\n%d / %d" % [display_name, level, int(ceil(health)), int(max_health)]

func is_dead() -> bool:
	return _dead

func take_damage(amount: float, attacker: Node3D) -> void:
	if _dead:
		return
	health = maxf(0.0, health - amount)
	target = attacker
	damaged.emit(self, amount)
	_refresh_label()
	if health <= 0.0:
		_die()

func _die() -> void:
	_dead = true
	visible = false
	collision_layer = 0
	collision_mask = 0
	_respawn_timer = 20.0
	died.emit(self)

func _respawn() -> void:
	_dead = false
	health = max_health
	target = null
	global_position = home_position
	visible = true
	collision_layer = 1
	collision_mask = 1
	_refresh_label()

func _physics_process(delta: float) -> void:
	if _dead:
		if _respawn_timer > 0.0:
			_respawn_timer -= delta
			if _respawn_timer <= 0.0:
				_respawn()
		return

	_attack_timer = maxf(0.0, _attack_timer - delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	var move_direction := Vector3.ZERO
	var move_speed := speed * 0.45

	if target != null and is_instance_valid(target):
		var to_target := target.global_position - global_position
		to_target.y = 0.0
		var distance := to_target.length()
		if distance > 30.0:
			target = null
		elif distance <= attack_range:
			if _attack_timer <= 0.0 and target.has_method("take_damage"):
				target.take_damage(damage)
				_attack_timer = attack_cooldown
		else:
			move_direction = to_target.normalized()
			move_speed = speed
	else:
		# Wander near home.
		_wander_timer -= delta
		var to_wander := _wander_target - global_position
		to_wander.y = 0.0
		if _wander_timer <= 0.0 or to_wander.length() < 0.8:
			_wander_timer = randf_range(2.5, 5.0)
			_wander_target = home_position + Vector3(randf_range(-7.0, 7.0), 0.0, randf_range(-7.0, 7.0))
		elif to_wander.length() > 0.8:
			move_direction = to_wander.normalized()

	velocity.x = move_direction.x * move_speed
	velocity.z = move_direction.z * move_speed
	if move_direction.length() > 0.01:
		var target_yaw := atan2(-move_direction.x, -move_direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(6.0 * delta, 0.0, 1.0))
	move_and_slide()
