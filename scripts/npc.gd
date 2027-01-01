class_name ThrenvaleNpc
extends CharacterBody3D

# Friendly NPC. Quest givers stand still; villagers wander using
# NavigationAgent3D over the flat placeholder navmesh built in main.gd.
# Recast Navigation (built into Godot) powers the agent under the hood.

const GRAVITY := 18.0

var display_name: String = "Villager"
var role: String = "villager" ## "quest_giver" or "villager"
var body_color: Color = Color(0.35, 0.6, 0.4)
var wander_radius: float = 14.0
var speed: float = 2.2

var home_position: Vector3
var _agent: NavigationAgent3D
var _label: Label3D
var _marker: Label3D
var _wait_timer: float = 0.0

func setup(p_name: String, p_role: String, color: Color) -> void:
	display_name = p_name
	role = p_role
	body_color = color

func _ready() -> void:
	home_position = global_position
	_build_body()
	_agent = NavigationAgent3D.new()
	_agent.path_desired_distance = 0.6
	_agent.target_desired_distance = 0.8
	_agent.avoidance_enabled = false
	add_child(_agent)
	# Defer first target until the navigation map has synced.
	_wait_timer = randf_range(0.5, 2.0)

func _build_body() -> void:
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.75
	collision.shape = capsule
	collision.position.y = 0.92
	add_child(collision)

	var body := MeshInstance3D.new()
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.42
	capsule_mesh.height = 1.75
	body.mesh = capsule_mesh
	body.position.y = 0.92
	var material := StandardMaterial3D.new()
	material.albedo_color = body_color
	material.roughness = 0.9
	body.material_override = material
	add_child(body)

	_label = Label3D.new()
	_label.text = display_name
	_label.position.y = 2.25
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 46
	_label.modulate = Color(0.85, 1.0, 0.8)
	_label.outline_size = 8
	add_child(_label)

	_marker = Label3D.new()
	_marker.text = "!"
	_marker.position.y = 2.85
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.font_size = 96
	_marker.modulate = Color(1.0, 0.85, 0.2)
	_marker.outline_size = 10
	_marker.visible = role == "quest_giver"
	add_child(_marker)

func set_quest_marker(symbol: String) -> void:
	# "!" = quest available, "?" = turn in, "" = none.
	_marker.text = symbol
	_marker.visible = symbol != ""
	_marker.modulate = Color(1.0, 0.85, 0.2) if symbol == "!" else Color(0.6, 1.0, 0.6)

func _pick_wander_target() -> void:
	var offset := Vector3(randf_range(-wander_radius, wander_radius), 0.0, randf_range(-wander_radius, wander_radius))
	_agent.target_position = home_position + offset

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	var move_direction := Vector3.ZERO
	if role != "quest_giver":
		if _wait_timer > 0.0:
			_wait_timer -= delta
			if _wait_timer <= 0.0:
				_pick_wander_target()
		elif _agent.is_navigation_finished():
			_wait_timer = randf_range(2.0, 5.0)
		else:
			var next_position := _agent.get_next_path_position()
			var to_next := next_position - global_position
			to_next.y = 0.0
			if to_next.length() > 0.25:
				move_direction = to_next.normalized()

	velocity.x = move_direction.x * speed
	velocity.z = move_direction.z * speed
	if move_direction.length() > 0.01:
		var target_yaw := atan2(-move_direction.x, -move_direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(6.0 * delta, 0.0, 1.0))
	move_and_slide()
