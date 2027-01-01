class_name EmbervalePlayer
extends CharacterBody3D

signal health_changed(current: float, maximum: float)
signal resource_changed(current: float, maximum: float)
signal died

const SPEED := 7.0
const TURN_SPEED := 10.0
const JUMP_VELOCITY := 6.5
const GRAVITY := 18.0

var max_health: float = 220.0
var health: float = 220.0
var max_resource: float = 100.0
var resource: float = 100.0
var resource_regen: float = 9.0
var level: int = 1
var controls_enabled: bool = true

var camera_yaw: float = 0.0
var camera_pitch: float = -0.38
var camera_distance: float = 9.0
var _dragging_camera: bool = false
var _body: MeshInstance3D
var _camera_pivot: Node3D
var _spring_arm: SpringArm3D
var _camera: Camera3D
var _name_label: Label3D

func _ready() -> void:
	_build_body()
	_build_camera()

func _build_body() -> void:
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.45
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = 0.95
	add_child(collision)

	_body = MeshInstance3D.new()
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.45
	capsule_mesh.height = 1.8
	_body.mesh = capsule_mesh
	_body.position.y = 0.95
	_body.material_override = _make_material(Color(0.25, 0.45, 0.85))
	add_child(_body)

	# Simple facing marker: a small orange nose cone on the front (-Z).
	var nose := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.16
	cone.height = 0.45
	nose.mesh = cone
	nose.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	nose.position = Vector3(0.0, 1.35, -0.55)
	nose.material_override = _make_material(Color(0.95, 0.55, 0.15))
	add_child(nose)

	_name_label = Label3D.new()
	_name_label.text = "Richard  Lv 1"
	_name_label.position.y = 2.35
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 48
	_name_label.modulate = Color(0.75, 0.9, 1.0)
	_name_label.outline_size = 8
	add_child(_name_label)

func _build_camera() -> void:
	_camera_pivot = Node3D.new()
	_camera_pivot.position.y = 1.8
	add_child(_camera_pivot)
	_spring_arm = SpringArm3D.new()
	_spring_arm.spring_length = camera_distance
	_spring_arm.margin = 0.4
	_camera_pivot.add_child(_spring_arm)
	_camera = Camera3D.new()
	_camera.fov = 65.0
	_spring_arm.add_child(_camera)
	_update_camera_transform()

func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	return material

func set_level(new_level: int) -> void:
	level = new_level
	max_health = 220.0 + float(level - 1) * 35.0
	health = max_health
	_name_label.text = "Richard  Lv %d" % level
	health_changed.emit(health, max_health)

func heal_full() -> void:
	health = max_health
	resource = max_resource
	health_changed.emit(health, max_health)
	resource_changed.emit(resource, max_resource)

func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - amount)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		died.emit()

func heal(amount: float) -> void:
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)

func spend_resource(amount: float) -> bool:
	if resource < amount:
		return false
	resource -= amount
	resource_changed.emit(resource, max_resource)
	return true

func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_RIGHT:
			_dragging_camera = button.pressed
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if button.pressed else Input.MOUSE_MODE_VISIBLE
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_distance = clampf(camera_distance - 1.0, 4.0, 16.0)
			_spring_arm.spring_length = camera_distance
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_distance = clampf(camera_distance + 1.0, 4.0, 16.0)
			_spring_arm.spring_length = camera_distance
	elif event is InputEventMouseMotion and _dragging_camera:
		var motion := event as InputEventMouseMotion
		camera_yaw -= motion.relative.x * 0.005
		camera_pitch = clampf(camera_pitch - motion.relative.y * 0.005, -1.1, 0.45)
		_update_camera_transform()

func _update_camera_transform() -> void:
	if _camera_pivot == null:
		return
	_camera_pivot.rotation = Vector3(camera_pitch, camera_yaw, 0.0)

func _physics_process(delta: float) -> void:
	if resource < max_resource:
		resource = minf(max_resource, resource + resource_regen * delta)
		resource_changed.emit(resource, max_resource)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif controls_enabled and Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY

	var input_vector := Vector2.ZERO
	if controls_enabled and health > 0.0:
		input_vector = Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	# Move relative to camera yaw. Forward is -Z in Godot.
	var basis_yaw := Basis(Vector3.UP, camera_yaw)
	var direction := (basis_yaw * Vector3(input_vector.x, 0.0, input_vector.y))
	direction.y = 0.0
	if direction.length() > 0.01:
		direction = direction.normalized()
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
		var target_yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(TURN_SPEED * delta, 0.0, 1.0))
	else:
		velocity.x = move_toward(velocity.x, 0.0, SPEED * delta * 4.0)
		velocity.z = move_toward(velocity.z, 0.0, SPEED * delta * 4.0)

	move_and_slide()
	# Keep the prototype inside the one-zone placeholder.
	global_position.x = clampf(global_position.x, -58.0, 58.0)
	global_position.z = clampf(global_position.z, -58.0, 58.0)
	if global_position.y < -5.0:
		global_position = Vector3(0.0, 2.0, 8.0)
		velocity = Vector3.ZERO
