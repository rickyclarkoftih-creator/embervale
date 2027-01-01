extends Node3D

# Threnvale Prototype v1 - one original zone, built procedurally so the
# scaffold runs without editor-authored scenes or external assets.
# Terrain3D / Effekseer replace the placeholder ground/particles later
# (see docs/TERRAIN3D_EFFEKSEER.md). No WoW assets or IP anywhere.

const PlayerScript := preload("res://scripts/player.gd")
const MobScript := preload("res://scripts/mob.gd")
const NpcScript := preload("res://scripts/npc.gd")

const ZONE_SIZE := 120.0
const AUTO_ATTACK_RANGE := 3.8
const AUTO_ATTACK_INTERVAL := 1.6

var state: GameState
var player: ThrenvalePlayer
var quest_giver: ThrenvaleNpc
var mobs: Array = []
var npcs: Array = []
var pickups: Array = [] ## {node: Node3D, kind: String, label: String, taken: bool}
var target_mob: ThrenvaleMob = null

var _auto_attack_timer: float = 0.0
var _cooldowns: Dictionary = {1: 0.0, 2: 0.0, 3: 0.0}
var _chat_open: bool = false

# HUD nodes
var _hp_bar: ProgressBar
var _resource_bar: ProgressBar
var _xp_bar: ProgressBar
var _player_frame_label: Label
var _target_frame: PanelContainer
var _target_label: Label
var _target_hp_bar: ProgressBar
var _quest_label: Label
var _gold_label: Label
var _chat_log: RichTextLabel
var _chat_input: LineEdit
var _action_labels: Dictionary = {}
var _center_message: Label
var _center_timer: float = 0.0

func _ready() -> void:
	randomize()
	state = GameState.new()
	state.changed.connect(_refresh_hud)
	state.leveled_up.connect(_on_leveled_up)
	state.quest_completed.connect(_on_quest_completed)
	state.quest_progressed.connect(_on_quest_progressed)

	_build_environment()
	_build_zone()
	_build_navigation()
	_spawn_player()
	_spawn_npcs()
	_spawn_mobs()
	_spawn_pickups()
	_build_hud()

	if state.load_game():
		_log_chat("[Game] Save loaded. Level %d, %d gold." % [state.level, state.gold])
	else:
		_log_chat("[Game] Welcome to Threnvale. Talk to Elder Mira (gold !) - press F beside her.")
	player.set_level(state.level)
	_refresh_hud()
	_update_quest_marker()

func _process(delta: float) -> void:
	_auto_attack_timer = maxf(0.0, _auto_attack_timer - delta)
	for key in _cooldowns.keys():
		_cooldowns[key] = maxf(0.0, float(_cooldowns[key]) - delta)
	if _center_timer > 0.0:
		_center_timer -= delta
		if _center_timer <= 0.0:
			_center_message.visible = false
	_update_auto_attack()
	_update_target_frame()
	_update_action_bar()
	_check_mob_aggro()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if _chat_open:
			return # LineEdit handles typing; Enter/Esc handled by its signals.
		match key.physical_keycode:
			KEY_ENTER, KEY_KP_ENTER:
				_open_chat()
			KEY_TAB:
				_cycle_target()
				get_viewport().set_input_as_handled()
			KEY_F:
				_interact()
			KEY_1:
				_use_ability(1)
			KEY_2:
				_use_ability(2)
			KEY_3:
				_use_ability(3)
			KEY_F5:
				if state.save_game():
					_show_center("Game saved")
					_log_chat("[Game] Saved to user://threnvale_save.json")
			KEY_F9:
				if state.load_game():
					player.set_level(state.level)
					player.heal_full()
					_show_center("Save loaded")
					_update_quest_marker()
				else:
					_show_center("No save found")
			KEY_ESCAPE:
				target_mob = null

# ---------------------------------------------------------------- world

func _make_material(color: Color, roughness: float = 0.95) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _build_environment() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)

	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.65, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.8, 0.95)
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color(0.65, 0.78, 0.95)
	env.fog_density = 0.004
	world_env.environment = env
	add_child(world_env)

func _add_box(parent: Node, size: Vector3, pos: Vector3, color: Color, solid: bool = true) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.position = pos
	mesh_instance.material_override = _make_material(color)
	parent.add_child(mesh_instance)
	if solid:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.add_child(collision)
		body.position = pos
		parent.add_child(body)
	return mesh_instance

func _add_tree(pos: Vector3, scale_factor: float) -> void:
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22 * scale_factor
	trunk_mesh.bottom_radius = 0.32 * scale_factor
	trunk_mesh.height = 2.4 * scale_factor
	trunk.mesh = trunk_mesh
	trunk.position = pos + Vector3(0.0, 1.2 * scale_factor, 0.0)
	trunk.material_override = _make_material(Color(0.35, 0.22, 0.13))
	add_child(trunk)
	var canopy := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.7 * scale_factor
	cone.height = 3.6 * scale_factor
	canopy.mesh = cone
	canopy.position = pos + Vector3(0.0, 4.0 * scale_factor, 0.0)
	canopy.material_override = _make_material(Color(0.16, 0.42, 0.2))
	add_child(canopy)

func _build_zone() -> void:
	# Placeholder terrain: one flat meadow plane. Terrain3D replaces this.
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(ZONE_SIZE, ZONE_SIZE)
	plane.subdivide_width = 24
	plane.subdivide_depth = 24
	ground.mesh = plane
	ground.material_override = _make_material(Color(0.32, 0.55, 0.28))
	add_child(ground)

	var ground_body := StaticBody3D.new()
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(ZONE_SIZE, 1.0, ZONE_SIZE)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.5
	ground_body.add_child(ground_collision)
	add_child(ground_body)

	# Dirt path through the village.
	_add_box(self, Vector3(4.0, 0.06, 70.0), Vector3(0.0, 0.03, 0.0), Color(0.55, 0.42, 0.28), false)

	# Village huts near spawn.
	_add_box(self, Vector3(6.0, 3.2, 5.0), Vector3(-8.0, 1.6, 14.0), Color(0.62, 0.48, 0.34))
	_add_box(self, Vector3(6.8, 0.5, 5.8), Vector3(-8.0, 3.45, 14.0), Color(0.45, 0.25, 0.15))
	_add_box(self, Vector3(5.0, 3.0, 5.0), Vector3(9.0, 1.5, 16.0), Color(0.58, 0.46, 0.36))
	_add_box(self, Vector3(5.8, 0.5, 5.8), Vector3(9.0, 3.25, 16.0), Color(0.4, 0.28, 0.18))
	_add_box(self, Vector3(4.0, 2.6, 4.0), Vector3(-11.0, 1.3, 4.0), Color(0.6, 0.5, 0.38))
	_add_box(self, Vector3(4.8, 0.5, 4.8), Vector3(-11.0, 2.85, 4.0), Color(0.48, 0.3, 0.16))

	# Standing stones (ember shard area).
	for i in range(5):
		var angle := TAU * float(i) / 5.0
		var stone_pos := Vector3(34.0 + cos(angle) * 6.0, 1.8, -30.0 + sin(angle) * 6.0)
		var stone := _add_box(self, Vector3(1.4, 3.6, 1.0), stone_pos, Color(0.45, 0.47, 0.52))
		stone.rotation.y = angle

	# Hills at the zone edge (visual only).
	for hill_data in [[-45.0, -40.0, 18.0], [42.0, 38.0, 15.0], [-42.0, 42.0, 13.0], [48.0, -8.0, 12.0]]:
		var hill := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = float(hill_data[2])
		sphere.height = float(hill_data[2]) * 0.9
		hill.mesh = sphere
		hill.position = Vector3(float(hill_data[0]), -float(hill_data[2]) * 0.55, float(hill_data[1]))
		hill.material_override = _make_material(Color(0.28, 0.5, 0.26))
		add_child(hill)

	# Trees and rocks scattered deterministically.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229
	for i in range(46):
		var pos := Vector3(rng.randf_range(-55.0, 55.0), 0.0, rng.randf_range(-55.0, 55.0))
		if pos.length() < 14.0:
			continue # keep the village clear
		_add_tree(pos, rng.randf_range(0.8, 1.5))
	for i in range(18):
		var pos := Vector3(rng.randf_range(-52.0, 52.0), 0.4, rng.randf_range(-52.0, 52.0))
		if pos.length() < 12.0:
			continue
		var rock := _add_box(self, Vector3.ONE * rng.randf_range(0.7, 1.6), pos, Color(0.5, 0.52, 0.55))
		rock.rotation = Vector3(rng.randf_range(0.0, 0.4), rng.randf_range(0.0, TAU), 0.0)

func _build_navigation() -> void:
	# Flat placeholder navmesh over the whole zone so NavigationAgent3D
	# villagers wander now; bake a real one once Terrain3D lands.
	var region := NavigationRegion3D.new()
	var nav_mesh := NavigationMesh.new()
	var half := ZONE_SIZE * 0.5 - 2.0
	var vertices := PackedVector3Array([
		Vector3(-half, 0.1, -half),
		Vector3(half, 0.1, -half),
		Vector3(half, 0.1, half),
		Vector3(-half, 0.1, half),
	])
	nav_mesh.vertices = vertices
	nav_mesh.add_polygon(PackedInt32Array([0, 1, 2]))
	nav_mesh.add_polygon(PackedInt32Array([0, 2, 3]))
	region.navigation_mesh = nav_mesh
	add_child(region)

func _spawn_player() -> void:
	player = PlayerScript.new()
	player.position = Vector3(0.0, 1.0, 10.0)
	add_child(player)
	player.health_changed.connect(func(_c: float, _m: float) -> void: _refresh_hud())
	player.resource_changed.connect(func(_c: float, _m: float) -> void: _refresh_hud())
	player.died.connect(_on_player_died)

func _spawn_npcs() -> void:
	quest_giver = NpcScript.new()
	quest_giver.setup("Elder Mira", "quest_giver", Color(0.75, 0.55, 0.2))
	quest_giver.position = Vector3(2.5, 0.5, 6.0)
	add_child(quest_giver)
	npcs.append(quest_giver)

	var villagers := [
		["Bram the Smith", Color(0.5, 0.35, 0.25), Vector3(-5.0, 0.5, 10.0)],
		["Sella", Color(0.35, 0.6, 0.45), Vector3(6.0, 0.5, 12.0)],
		["Old Fenwick", Color(0.45, 0.45, 0.6), Vector3(-3.0, 0.5, 2.0)],
	]
	for entry in villagers:
		var npc: ThrenvaleNpc = NpcScript.new()
		npc.setup(String(entry[0]), "villager", entry[1])
		npc.position = entry[2]
		add_child(npc)
		npcs.append(npc)

func _spawn_mobs() -> void:
	var boar := {
		"kind": "thornback_boar", "display_name": "Thornback Boar", "level": 1,
		"max_health": 90.0, "damage": 7.0, "xp_reward": 25,
		"gold_min": 1, "gold_max": 4, "loot_item": "Boar Hide",
		"body_color": Color(0.45, 0.3, 0.2), "body_scale": 1.0, "speed": 3.6,
	}
	var wolf := {
		"kind": "duskfang_wolf", "display_name": "Duskfang Wolf", "level": 2,
		"max_health": 120.0, "damage": 10.0, "xp_reward": 38,
		"gold_min": 2, "gold_max": 6, "loot_item": "Wolf Fang",
		"body_color": Color(0.32, 0.34, 0.4), "body_scale": 0.95, "speed": 4.6,
	}
	var boss := {
		"kind": "old_bristle", "display_name": "Old Bristle", "level": 4,
		"max_health": 420.0, "damage": 16.0, "xp_reward": 150,
		"gold_min": 25, "gold_max": 40, "loot_item": "Bristleheart Trophy",
		"body_color": Color(0.38, 0.22, 0.14), "body_scale": 1.9, "speed": 3.9,
	}
	var spawns: Array = []
	for pos in [Vector3(-16, 0.5, -8), Vector3(-22, 0.5, -16), Vector3(-12, 0.5, -22),
			Vector3(14, 0.5, -14), Vector3(20, 0.5, -6), Vector3(-26, 0.5, 2)]:
		spawns.append([boar, pos])
	for pos in [Vector3(-30, 0.5, -34), Vector3(-20, 0.5, -40), Vector3(8, 0.5, -36),
			Vector3(18, 0.5, -42), Vector3(-38, 0.5, -24)]:
		spawns.append([wolf, pos])
	spawns.append([boss, Vector3(-34, 0.5, -14)])

	for entry in spawns:
		var mob: ThrenvaleMob = MobScript.new()
		mob.setup(entry[0])
		mob.position = entry[1]
		add_child(mob)
		mob.died.connect(_on_mob_died)
		mobs.append(mob)

func _spawn_pickups() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in range(10):
		var pos := Vector3(rng.randf_range(-30.0, 30.0), 0.35, rng.randf_range(-30.0, 2.0))
		_add_pickup(pos, "sunpetal", "Sunpetal Bloom", Color(1.0, 0.8, 0.25))
	for pos in [Vector3(34, 0.5, -30), Vector3(30, 0.5, -26), Vector3(38, 0.5, -34),
			Vector3(31, 0.5, -35), Vector3(37, 0.5, -25)]:
		_add_pickup(pos, "ember_shard", "Ember Shard", Color(1.0, 0.45, 0.15))

func _add_pickup(pos: Vector3, kind: String, label: String, color: Color) -> void:
	var node := Node3D.new()
	node.position = pos
	add_child(node)
	var mesh_instance := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.32
	sphere.height = 0.64
	mesh_instance.mesh = sphere
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.8
	mesh_instance.material_override = material
	node.add_child(mesh_instance)
	var label3d := Label3D.new()
	label3d.text = label
	label3d.position.y = 0.9
	label3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label3d.font_size = 40
	label3d.modulate = Color(1.0, 0.95, 0.7)
	label3d.outline_size = 8
	node.add_child(label3d)
	pickups.append({"node": node, "kind": kind, "label": label, "taken": false})

# ---------------------------------------------------------------- combat

func _check_mob_aggro() -> void:
	for mob in mobs:
		if mob.is_dead() or mob.target != null:
			continue
		if mob.global_position.distance_to(player.global_position) <= mob.aggro_range:
			# Only wolves/boss aggro on sight; boars are neutral until hit.
			if mob.kind != "thornback_boar":
				mob.target = player

func _cycle_target() -> void:
	var alive: Array = []
	for mob in mobs:
		if not mob.is_dead() and mob.global_position.distance_to(player.global_position) < 45.0:
			alive.append(mob)
	if alive.is_empty():
		target_mob = null
		_log_chat("[Game] No targets nearby.")
		return
	alive.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
	var index := alive.find(target_mob)
	target_mob = alive[(index + 1) % alive.size()]
	_log_chat("[Target] %s (Lv %d)" % [target_mob.display_name, target_mob.level])

func _update_auto_attack() -> void:
	if target_mob == null or target_mob.is_dead() or player.health <= 0.0:
		return
	if player.global_position.distance_to(target_mob.global_position) > AUTO_ATTACK_RANGE:
		return
	if _auto_attack_timer > 0.0:
		return
	_auto_attack_timer = AUTO_ATTACK_INTERVAL
	var damage := randf_range(11.0, 17.0) + float(state.level - 1) * 3.0
	_deal_damage_to_target(damage, "Auto-attack")

func _deal_damage_to_target(damage: float, source: String) -> void:
	if target_mob == null or not is_instance_valid(target_mob):
		return
	# Capture before damage: a killing blow frees the mob, so reading
	# display_name/global_position afterwards would touch a Nil object.
	var mob_name: String = target_mob.display_name
	var mob_pos: Vector3 = target_mob.global_position
	target_mob.take_damage(damage, player)
	_log_chat("[Combat] %s hits %s for %d." % [source, mob_name, int(round(damage))])
	_spawn_hit_flash(mob_pos + Vector3(0.0, 1.2, 0.0))

func _spawn_hit_flash(pos: Vector3) -> void:
	# Placeholder particle burst; Effekseer effects replace this later.
	var particles := GPUParticles3D.new()
	particles.position = pos
	particles.amount = 14
	particles.lifetime = 0.45
	particles.one_shot = true
	particles.explosiveness = 0.9
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.0, 1.0, 0.0)
	process.spread = 55.0
	process.initial_velocity_min = 2.0
	process.initial_velocity_max = 4.5
	process.gravity = Vector3(0.0, -6.0, 0.0)
	process.scale_min = 0.05
	process.scale_max = 0.12
	process.color = Color(1.0, 0.6, 0.2)
	particles.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	var quad_material := StandardMaterial3D.new()
	quad_material.albedo_color = Color(1.0, 0.6, 0.2)
	quad_material.emission_enabled = true
	quad_material.emission = Color(1.0, 0.5, 0.15)
	quad_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = quad_material
	particles.draw_pass_1 = quad
	add_child(particles)
	particles.emitting = true
	var timer := get_tree().create_timer(1.0)
	timer.timeout.connect(particles.queue_free)

func _use_ability(slot: int) -> void:
	if float(_cooldowns[slot]) > 0.0 or player.health <= 0.0:
		return
	match slot:
		1: # Ember Strike
			if target_mob == null or target_mob.is_dead():
				_log_chat("[Game] No target. Press Tab.")
				return
			if player.global_position.distance_to(target_mob.global_position) > AUTO_ATTACK_RANGE + 0.6:
				_log_chat("[Game] Out of range.")
				return
			if not player.spend_resource(15.0):
				_log_chat("[Game] Not enough energy.")
				return
			_cooldowns[1] = 4.0
			_deal_damage_to_target(randf_range(24.0, 34.0) + float(state.level) * 2.0, "Ember Strike")
		2: # Heavy Blow
			if target_mob == null or target_mob.is_dead():
				_log_chat("[Game] No target. Press Tab.")
				return
			if player.global_position.distance_to(target_mob.global_position) > AUTO_ATTACK_RANGE + 0.6:
				_log_chat("[Game] Out of range.")
				return
			if not player.spend_resource(30.0):
				_log_chat("[Game] Not enough energy.")
				return
			_cooldowns[2] = 9.0
			_deal_damage_to_target(randf_range(45.0, 65.0) + float(state.level) * 3.0, "Heavy Blow")
		3: # Mend
			if not player.spend_resource(25.0):
				_log_chat("[Game] Not enough energy.")
				return
			_cooldowns[3] = 12.0
			var amount := 55.0 + float(state.level) * 8.0
			player.heal(amount)
			_log_chat("[Combat] Mend restores %d health." % int(round(amount)))
			_spawn_hit_flash(player.global_position + Vector3(0.0, 1.4, 0.0))

func _on_mob_died(mob: ThrenvaleMob) -> void:
	var gold := randi_range(mob.gold_min, mob.gold_max)
	state.add_gold(gold)
	state.add_item(mob.loot_item)
	state.add_xp(mob.xp_reward)
	state.record_event("kill", mob.kind)
	_log_chat("[Loot] %s: %d gold, %s, %d XP." % [mob.display_name, gold, mob.loot_item, mob.xp_reward])
	if target_mob == mob:
		target_mob = null
	_refresh_hud()
	_update_quest_marker()

func _on_player_died() -> void:
	_show_center("You died - respawning in the village")
	_log_chat("[Game] You died. Respawning at Threnvale village, no penalty in v1.")
	await get_tree().create_timer(2.0).timeout
	player.global_position = Vector3(0.0, 1.0, 10.0)
	player.velocity = Vector3.ZERO
	player.heal_full()
	for mob in mobs:
		if mob.target == player:
			mob.target = null

# ---------------------------------------------------------------- quests

func _interact() -> void:
	# Quest giver first, then nearby pickups.
	if quest_giver != null and player.global_position.distance_to(quest_giver.global_position) <= 4.0:
		_talk_to_quest_giver()
		return
	for entry in pickups:
		if bool(entry["taken"]):
			continue
		var node: Node3D = entry["node"]
		if player.global_position.distance_to(node.global_position) <= 3.2:
			entry["taken"] = true
			node.visible = false
			state.add_item(String(entry["label"]))
			state.record_event("collect", String(entry["kind"]))
			_log_chat("[Loot] Collected %s." % String(entry["label"]))
			# Respawn the node after 30s so the chain is always completable.
			var timer := get_tree().create_timer(30.0)
			timer.timeout.connect(func() -> void:
				entry["taken"] = false
				node.visible = true)
			_refresh_hud()
			_update_quest_marker()
			return
	_log_chat("[Game] Nothing to interact with here. F works beside Elder Mira or glowing pickups.")

func _talk_to_quest_giver() -> void:
	if state.quest_active and state.quest_ready_to_turn_in:
		var done := state.turn_in_quest()
		_log_chat("[Quest] Complete: %s (+%d XP, +%d gold)" % [String(done.get("title", "")), int(done.get("xp", 0)), int(done.get("gold", 0))])
		_show_center("Quest complete!")
		_update_quest_marker()
		# Chain straight into the next quest offer.
		_talk_to_quest_giver()
		return
	if state.quest_active:
		var quest := state.current_quest()
		_log_chat("[Elder Mira] %s (%d/%d). Return when it is done." % [String(quest.get("title", "")), state.quest_progress, int(quest.get("needed", 1))])
		return
	var next_quest := state.current_quest()
	if next_quest.is_empty():
		_log_chat("[Elder Mira] Threnvale is safe thanks to you. (Quest chain finished - v1 content complete.)")
		return
	state.accept_quest()
	_log_chat("[Quest] Accepted: %s - %s" % [String(next_quest.get("title", "")), String(next_quest.get("text", ""))])
	_show_center("Quest accepted: " + String(next_quest.get("title", "")))
	_refresh_hud()
	_update_quest_marker()

func _update_quest_marker() -> void:
	if quest_giver == null:
		return
	if state.quest_active and state.quest_ready_to_turn_in:
		quest_giver.set_quest_marker("?")
	elif not state.quest_active and not state.current_quest().is_empty():
		quest_giver.set_quest_marker("!")
	else:
		quest_giver.set_quest_marker("")

func _on_quest_progressed(quest: Dictionary, progress: int) -> void:
	_log_chat("[Quest] %s: %d/%d" % [String(quest.get("title", "")), progress, int(quest.get("needed", 1))])
	if progress >= int(quest.get("needed", 1)):
		_show_center("Objective complete - return to Elder Mira")
	_update_quest_marker()

func _on_quest_completed(_quest: Dictionary) -> void:
	_refresh_hud()

func _on_leveled_up(new_level: int) -> void:
	player.set_level(new_level)
	player.heal_full()
	_show_center("Level %d!" % new_level)
	_log_chat("[Game] Ding! Level %d. Health restored." % new_level)
	state.save_game()

# ---------------------------------------------------------------- HUD/chat

func _style_panel() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.06, 0.09, 0.78)
	style.border_color = Color(0.75, 0.6, 0.3)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10.0)
	return style

func _make_bar(color: Color, width: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(width, 18.0)
	bar.show_percentage = false
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.12, 0.12, 0.14)
	background.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", background)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	return bar

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	# Player frame, top-left.
	var player_panel := PanelContainer.new()
	player_panel.add_theme_stylebox_override("panel", _style_panel())
	player_panel.position = Vector2(16.0, 16.0)
	canvas.add_child(player_panel)
	var player_box := VBoxContainer.new()
	player_panel.add_child(player_box)
	_player_frame_label = Label.new()
	_player_frame_label.text = "Richard  Lv 1"
	player_box.add_child(_player_frame_label)
	_hp_bar = _make_bar(Color(0.2, 0.75, 0.3), 230.0)
	player_box.add_child(_hp_bar)
	_resource_bar = _make_bar(Color(0.25, 0.45, 0.95), 230.0)
	player_box.add_child(_resource_bar)
	_gold_label = Label.new()
	player_box.add_child(_gold_label)

	# Target frame, top-center-left.
	_target_frame = PanelContainer.new()
	_target_frame.add_theme_stylebox_override("panel", _style_panel())
	_target_frame.position = Vector2(300.0, 16.0)
	_target_frame.visible = false
	canvas.add_child(_target_frame)
	var target_box := VBoxContainer.new()
	_target_frame.add_child(target_box)
	_target_label = Label.new()
	target_box.add_child(_target_label)
	_target_hp_bar = _make_bar(Color(0.85, 0.25, 0.2), 200.0)
	target_box.add_child(_target_hp_bar)

	# Quest tracker, right side.
	var quest_panel := PanelContainer.new()
	quest_panel.add_theme_stylebox_override("panel", _style_panel())
	quest_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	quest_panel.position = Vector2(-330.0, 16.0)
	quest_panel.custom_minimum_size = Vector2(310.0, 0.0)
	canvas.add_child(quest_panel)
	_quest_label = Label.new()
	_quest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_panel.add_child(_quest_label)

	# Help, top-center.
	var help := Label.new()
	help.text = "WASD move - Right-drag camera - Wheel zoom - Tab target - 1/2/3 abilities - F interact - Enter chat - F5 save"
	help.set_anchors_preset(Control.PRESET_CENTER_TOP)
	help.position = Vector2(-330.0, 10.0)
	help.add_theme_color_override("font_shadow_color", Color.BLACK)
	canvas.add_child(help)

	# Center message.
	_center_message = Label.new()
	_center_message.set_anchors_preset(Control.PRESET_CENTER)
	_center_message.position = Vector2(-250.0, -140.0)
	_center_message.custom_minimum_size = Vector2(500.0, 40.0)
	_center_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_message.add_theme_font_size_override("font_size", 30)
	_center_message.add_theme_color_override("font_color", Color(1.0, 0.88, 0.4))
	_center_message.add_theme_color_override("font_shadow_color", Color.BLACK)
	_center_message.visible = false
	canvas.add_child(_center_message)

	# Action bar, bottom-center.
	var action_panel := PanelContainer.new()
	action_panel.add_theme_stylebox_override("panel", _style_panel())
	action_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	action_panel.position = Vector2(-190.0, -118.0)
	canvas.add_child(action_panel)
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	action_panel.add_child(action_row)
	var abilities := {1: "1\nEmber Strike", 2: "2\nHeavy Blow", 3: "3\nMend"}
	for slot in abilities.keys():
		var label := Label.new()
		label.custom_minimum_size = Vector2(104.0, 54.0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.text = String(abilities[slot])
		action_row.add_child(label)
		_action_labels[slot] = label

	# XP bar, very bottom.
	_xp_bar = _make_bar(Color(0.62, 0.35, 0.9), 700.0)
	_xp_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_xp_bar.position = Vector2(-350.0, -34.0)
	_xp_bar.custom_minimum_size = Vector2(700.0, 14.0)
	canvas.add_child(_xp_bar)

	# Chat, bottom-left.
	var chat_panel := PanelContainer.new()
	chat_panel.add_theme_stylebox_override("panel", _style_panel())
	chat_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	chat_panel.position = Vector2(16.0, -252.0)
	chat_panel.custom_minimum_size = Vector2(430.0, 236.0)
	canvas.add_child(chat_panel)
	var chat_box := VBoxContainer.new()
	chat_panel.add_child(chat_box)
	_chat_log = RichTextLabel.new()
	_chat_log.custom_minimum_size = Vector2(410.0, 182.0)
	_chat_log.scroll_following = true
	_chat_log.fit_content = false
	chat_box.add_child(_chat_log)
	_chat_input = LineEdit.new()
	_chat_input.placeholder_text = "Press Enter to chat (local only in v1)"
	_chat_input.editable = false
	_chat_input.text_submitted.connect(_on_chat_submitted)
	chat_box.add_child(_chat_input)

func _refresh_hud() -> void:
	if _hp_bar == null or player == null:
		return
	_player_frame_label.text = "Richard  Lv %d" % state.level
	_hp_bar.max_value = player.max_health
	_hp_bar.value = player.health
	_resource_bar.max_value = player.max_resource
	_resource_bar.value = player.resource
	_xp_bar.max_value = state.xp_for_next_level()
	_xp_bar.value = state.xp
	var items_text := ""
	for item_name in state.inventory.keys():
		items_text += "%s x%d  " % [String(item_name), int(state.inventory[item_name])]
	_gold_label.text = "Gold: %d   XP: %d/%d\n%s" % [state.gold, state.xp, state.xp_for_next_level(), items_text]
	if state.quest_active:
		var quest := state.current_quest()
		var suffix := " - RETURN TO ELDER MIRA" if state.quest_ready_to_turn_in else ""
		_quest_label.text = "QUEST: %s\n%s\nProgress: %d/%d%s" % [
			String(quest.get("title", "")), String(quest.get("text", "")),
			state.quest_progress, int(quest.get("needed", 1)), suffix]
	elif state.current_quest().is_empty():
		_quest_label.text = "QUESTS: Chain complete. Threnvale is safe."
	else:
		_quest_label.text = "QUEST: Talk to Elder Mira in the village (gold !, press F)."

func _update_target_frame() -> void:
	if _target_frame == null:
		return
	if target_mob == null or target_mob.is_dead():
		_target_frame.visible = false
		return
	_target_frame.visible = true
	_target_label.text = "%s  Lv %d" % [target_mob.display_name, target_mob.level]
	_target_hp_bar.max_value = target_mob.max_health
	_target_hp_bar.value = target_mob.health

func _update_action_bar() -> void:
	var names := {1: "Ember Strike", 2: "Heavy Blow", 3: "Mend"}
	for slot in names.keys():
		var label: Label = _action_labels.get(slot)
		if label == null:
			continue
		var remaining := float(_cooldowns[slot])
		if remaining > 0.0:
			label.text = "%d\n%s\n%.1fs" % [slot, String(names[slot]), remaining]
			label.modulate = Color(0.55, 0.55, 0.55)
		else:
			label.text = "%d\n%s" % [slot, String(names[slot])]
			label.modulate = Color.WHITE

func _show_center(text: String) -> void:
	_center_message.text = text
	_center_message.visible = true
	_center_timer = 3.0

func _log_chat(text: String) -> void:
	if _chat_log != null:
		_chat_log.append_text(text + "\n")

func _open_chat() -> void:
	_chat_open = true
	player.controls_enabled = false
	_chat_input.editable = true
	_chat_input.grab_focus()

func _close_chat() -> void:
	_chat_open = false
	player.controls_enabled = true
	_chat_input.editable = false
	_chat_input.clear()
	_chat_input.release_focus()

func _on_chat_submitted(text: String) -> void:
	var message := text.strip_edges()
	_close_chat()
	if message == "":
		return
	_log_chat("[Richard] " + message)
	# Local-only chat in v1. Nakama chat channels replace this stub;
	# see server/README.md. Villagers answer simple greetings.
	var lower := message.to_lower()
	if lower.contains("hello") or lower.contains("hi"):
		_log_chat("[Sella] Hello, Richard! Mind the duskfangs past the treeline.")
	elif lower.contains("quest"):
		_log_chat("[Elder Mira] Come speak with me in the village, dear. (Press F beside me.)")
	elif lower.contains("vyxa"):
		_log_chat("[Game] Vyxa AI-player hook: not wired in v1. See ARCHITECTURE.md.")
