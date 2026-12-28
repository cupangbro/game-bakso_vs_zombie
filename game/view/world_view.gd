extends Node3D
## Menggambar state GameSim. Tidak mengubah aturan atau hasil tempur.

const Config := preload("res://core/config.gd")
const GameSim := preload("res://core/game_sim.gd")
const Models := preload("res://view/models.gd")
const Unit := preload("res://core/unit.gd")

const GRANDPA_POSITIONS: Array[Vector3] = [Vector3(-2.6, 1.2, 0.15), Vector3(2.6, 1.2, 0.15)]
const WALL_PIECES := 9
## Jeda visual agar kakek sempat berbalik; barang tetap mendarat pada tick yang sama.
const THROW_TURN_TIME := 0.15
## Tetap menghadap zombie di antara lemparan beruntun, supaya tidak berputar bolak-balik.
const THROW_STANCE_TIME := 1.4
const VENDOR_SPOT := Vector3(-2.35, 0, 3.0)
const BUNKER := Vector3(5.2, 0, 11.5)

const SUN_ENERGY := 0.75
const SUN_ENERGY_NO_SHADOW := 2.0

var sim: GameSim
var unit_shadows := true
var camera: Camera3D

var _meshes := {}
var _unit_nodes := {}
var _pool: Array[MeshInstance3D] = []
var _wall_nodes: Array[MeshInstance3D] = []
var _houses: Array[MeshInstance3D] = []
var _grandpas: Array[MeshInstance3D] = []
var _grandpa_swing := [0.0, 0.0]
var _grandpa_stance := [0.0, 0.0]
var _cart: MeshInstance3D
var _vendor: MeshInstance3D
var _projectiles: Array[Dictionary] = []
var _puffs: Array[Dictionary] = []
var _puff_mesh: SphereMesh
var _warning_fill: CylinderMesh
var _warning_edge: TorusMesh
var _warning_fill_material: StandardMaterial3D
var _warning_edge_material: StandardMaterial3D
var _warnings := {}
var _bubble_mesh: SphereMesh
var _bubble_material: StandardMaterial3D
var _bubbles := {}
var _charges := {}
var _broths: Array[Dictionary] = []
var _charge_mesh: SphereMesh
var _broth_material: StandardMaterial3D
var _shake := 0.0
var _attack_flash := {}
var _clock := 0.0
var _sun: DirectionalLight3D


func setup(game: GameSim) -> void:
	sim = game
	_build_meshes()
	_build_scene()


func _build_meshes() -> void:
	for i in 4:
		_meshes["customer%d" % i] = Models.customer(i)
		_meshes["eating%d" % i] = Models.customer(i, true)
		_meshes["item%d" % i] = Models.thrown_item(i)
	for tier in range(1, Config.TIERS.size() + 1):
		_meshes["soldier%d" % tier] = Models.soldier(tier, false)
		_meshes["soldier%d_gold" % tier] = Models.soldier(tier, true)
	_meshes["zombie"] = Models.zombie()
	for pose in ["siaga", "ancang", "hantam"]:
		_meshes["troll_" + pose] = Models.troll(pose)
	# Tepi luar garis tepat di radius damage; isiannya yang bertambah sampai hantaman.
	_warning_edge = TorusMesh.new()
	_warning_edge.outer_radius = Config.TROLL_SLAM_RADIUS
	_warning_edge.inner_radius = Config.TROLL_SLAM_RADIUS - 0.2
	_warning_edge.rings = 48
	_warning_edge.ring_segments = 6
	_warning_fill = Models.tube(Config.TROLL_SLAM_RADIUS, Config.TROLL_SLAM_RADIUS, 0.04)
	_warning_fill.radial_segments = 48
	_warning_edge_material = _flat_material(Color(1.0, 0.1, 0.05))
	_warning_fill_material = _flat_material(Color(0.95, 0.12, 0.08, 0.45))
	_puff_mesh = Models.ball(0.35)
	_bubble_mesh = Models.ball(1.15)
	_bubble_mesh.radial_segments = 24
	_bubble_mesh.rings = 12
	_charge_mesh = Models.ball(0.5)
	_broth_material = _flat_material(Color(1.0, 0.62, 0.12, 0.9))
	_bubble_material = StandardMaterial3D.new()
	_bubble_material.albedo_color = Color(0.35, 0.8, 1.0, 0.42)
	_bubble_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bubble_material.rim_enabled = true
	_bubble_material.emission_enabled = true
	_bubble_material.emission = Color(0.15, 0.4, 0.55)


func _flat_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _build_scene() -> void:
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 29
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 24.5, 20.5), Vector3(0, 0, -0.2))

	_sun = DirectionalLight3D.new()
	var sun := _sun
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = SUN_ENERGY
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.3, 0.5, 0.36)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.75, 0.82, 0.95)
	world.environment.ambient_light_energy = 0.42
	add_child(world)

	_ground(Vector3(40, 0.2, 60), Color(0.45, 0.66, 0.38), Vector3(0, -0.12, -5))
	_ground(Vector3(11.5, 0.2, 18), Color(0.62, 0.72, 0.4), Vector3(0, -0.1, -9))
	_ground(Vector3(12, 0.2, 16), Color(0.82, 0.7, 0.5), Vector3(0, -0.09, 8.2))

	var tree := Models.tree()
	var palm := Models.coconut_palm()
	for i in 11:
		for side in [-1.0, 1.0]:
			_add(palm if i % 3 == 1 else tree, Vector3(side * (6.7 + (i % 3) * 0.7), 0, -20 + i * 2.0))
	for i in 9:
		_add(tree, Vector3(-6.0 + i * 1.5, 0, -20.5 - (i % 2) * 1.2))
	var wall_mesh := Models.wall_piece()
	for i in WALL_PIECES:
		_wall_nodes.append(_add(wall_mesh, Vector3((i - 4) * 1.26, 0, Config.WALL_Y)))
	var house_a := Models.house(Color(0.95, 0.88, 0.72), Color(0.8, 0.35, 0.25))
	var house_b := Models.house(Color(0.75, 0.87, 0.9), Color(0.55, 0.35, 0.25))
	for i in 4:
		_houses.append(_add(house_a if i % 2 == 0 else house_b, Vector3(-5.2 if i < 2 else 5.2, 0, 3.0 + (i % 2) * 5.0)))
	for slot in Config.SERVING_SLOTS:
		var at := sim.table_position(slot)
		_add(Models.table(), Vector3(at.x, 0, at.y - 0.55))
	_cart = _add(Models.cart(), Vector3(Config.CART.x, 0, Config.CART.y - 0.9))
	_vendor = _add(Models.vendor(), VENDOR_SPOT)
	_vendor.scale = Vector3.ONE * 1.3
	for i in 2:
		_grandpas.append(_add(Models.grandpa(i == 0), GRANDPA_POSITIONS[i]))
		_grandpas[i].scale = Vector3.ONE * 1.25


func _ground(size: Vector3, color: Color, at: Vector3) -> void:
	_add(Models.build([[Models.box(size.x, size.y, size.z), color, Vector3.ZERO]]), at)


func _add(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	add_child(node)
	return node


## Tingkat 0 lengkap, 1 tanpa bayangan karakter, 2 tanpa semua bayangan dan resolusi 3D lebih rendah.
func set_quality(level: int) -> void:
	unit_shadows = level == 0
	_sun.shadow_enabled = level < 2
	# Perender Compatibility mencampur cahaya berbayang secara terpisah, sehingga lebih terang.
	_sun.light_energy = SUN_ENERGY if level < 2 else SUN_ENERGY_NO_SHADOW
	for node: MeshInstance3D in _unit_nodes.values() + _pool:
		_apply_shadow(node)
	get_viewport().msaa_3d = Viewport.MSAA_2X if level < 2 else Viewport.MSAA_DISABLED
	get_viewport().scaling_3d_scale = 1.0 if level < 2 else 0.75


func _apply_shadow(node: MeshInstance3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if unit_shadows \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func handle_fx(item: Dictionary) -> void:
	match item.type:
		"hit", "bite", "wall_hit":
			_attack_flash[item.unit.id] = 1.0
		"throw":
			_grandpa_swing[item.grandpa] = 1.0
			_grandpa_stance[item.grandpa] = THROW_STANCE_TIME
			var node := _add(_meshes["item%d" % (randi() % 4)], GRANDPA_POSITIONS[item.grandpa])
			node.visible = false
			node.scale = Vector3.ONE * clampf(1.0 + item.packet / 100.0, 1.0, 2.2)
			_projectiles.append({"node": node, "from": GRANDPA_POSITIONS[item.grandpa] + Vector3.UP * 1.5,
				"target": item.target, "age": 0.0})
		"zombie_down":
			if item.troll:
				for i in 7:
					_puff(item.pos + Vector2.from_angle(i * TAU / 7), Color(0.72, 0.6, 0.88), 2.2)
			else:
				_puff(item.pos, Color(0.75, 0.95, 0.78))
		"slam":
			_attack_flash[item.unit.id] = 1.0
			_shake = 1.0
			for i in 12:
				_puff(item.pos + Vector2.from_angle(i * TAU / 12) * Config.TROLL_SLAM_RADIUS, Color(0.95, 0.8, 0.55), 1.5)
		"ulti":
			_shake = 0.6
			_start_broth(item.pos, item.direction)
		"ulti_hit":
			_puff(item.pos, Color(1.0, 0.7, 0.2), 1.3)
		"soldier_down":
			_puff(item.pos, Color(0.98, 0.85, 0.7))
		"mutate":
			_puff(item.pos, Color(1.0, 0.85, 0.3))
		"evolve":
			for i in 4:
				_puff(item.pos + Vector2.from_angle(i * TAU / 4) * 0.6, Color(0.6, 1.0, 0.7), 1.0)
		"shield":
			_puff(item.pos, Color(0.55, 0.9, 1.0), 1.4)
		"gift_mutate":
			for offset in [Vector2(-0.6, 0), Vector2(0.6, 0), Vector2(0, 0.6)]:
				_puff(item.pos + offset, Color(1.0, 0.85, 0.3), 1.2)
		"throw_hit":
			_puff(item.pos, Color(1.0, 0.95, 0.8), 0.6)
		"phase":
			if item.phase == GameSim.Phase.COLLAPSED:
				for i in WALL_PIECES:
					_puff(Vector2((i - 4) * 1.26, 0), Color(0.8, 0.7, 0.6), 1.6)


## Gelombang kuah berpijar yang menyapu jalur ulti: jalur menyala di tanah dan ombak yang maju.
func _start_broth(at: Vector2, direction: Vector2) -> void:
	var root := Node3D.new()
	root.position = Vector3(at.x, 0.0, at.y)
	root.rotation.y = atan2(-direction.x, -direction.y)
	add_child(root)
	var trail := MeshInstance3D.new()
	trail.mesh = Models.box(Config.ULTI_HALF_WIDTH * 2.0, 0.05, Config.ULTI_LENGTH)
	trail.material_override = _flat_material(Color(1.0, 0.5, 0.08, 0.55))
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.position = Vector3(0.0, 0.08, -Config.ULTI_LENGTH / 2.0)
	root.add_child(trail)
	var crest := Node3D.new()
	root.add_child(crest)
	for i in 7:
		var drop := MeshInstance3D.new()
		drop.mesh = _charge_mesh
		drop.material_override = _broth_material
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var side := (i - 3) / 3.0
		drop.position = Vector3(side * Config.ULTI_HALF_WIDTH, 0.5, absf(side) * 0.9)
		drop.scale = Vector3(1.5, 2.2 - absf(side), 1.3)
		crest.add_child(drop)
	_broths.append({"root": root, "trail": trail, "crest": crest, "age": 0.0})


## Bola kuah yang membesar di atas kepala selama prajurit mengumpulkan energi.
func _update_charge(unit: Unit, node: MeshInstance3D) -> void:
	if unit.ulti_timer == 0:
		_clear_charge(unit.id)
		return
	if not _charges.has(unit.id):
		var ball := _add(_charge_mesh, Vector3.ZERO)
		ball.material_override = _broth_material
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_charges[unit.id] = ball
	var progress := 1.0 - float(unit.ulti_timer) / Config.ULTI_CHARGE_TICKS
	var charge: MeshInstance3D = _charges[unit.id]
	charge.position = node.position + Vector3.UP * 2.6
	charge.scale = Vector3.ONE * (0.5 + progress * 1.6 + sin(_clock * 20.0) * 0.08)


func _clear_charge(id: int) -> void:
	if _charges.has(id):
		(_charges[id] as Node).queue_free()
		_charges.erase(id)


func _puff(at: Vector2, color: Color, size := 1.0) -> void:
	if _puffs.size() > 40:
		return
	var node := MeshInstance3D.new()
	node.mesh = _puff_mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	node.material_override = material
	node.position = Vector3(at.x, 0.8, at.y)
	add_child(node)
	_puffs.append({"node": node, "age": 0.0, "size": size})


## alpha: posisi antara tick sebelumnya dan tick sekarang (0..1).
func refresh(alpha: float, delta: float) -> void:
	_clock += delta
	var alive := {}
	for unit in sim.customers + sim.soldiers + sim.zombies + sim.visible_base():
		alive[unit.id] = true
		_update_unit(unit, alpha, delta)
	for id in _unit_nodes.keys():
		if not alive.has(id):
			var node: MeshInstance3D = _unit_nodes[id]
			node.visible = false
			_pool.append(node)
			_unit_nodes.erase(id)
			_attack_flash.erase(id)
			_clear_warning(id)
			_clear_bubble(id)
			_clear_charge(id)
	_update_village(delta)
	_update_effects(delta)


func unit_world_position(unit: Unit, alpha: float) -> Vector3:
	var at := unit.prev_pos.lerp(unit.pos, alpha)
	return Vector3(at.x, 0, at.y)


func _update_unit(unit: Unit, alpha: float, delta: float) -> void:
	var node: MeshInstance3D = _unit_nodes.get(unit.id)
	if node == null:
		node = _pool.pop_back() if not _pool.is_empty() else _add(null, Vector3.ZERO)
		node.visible = true
		_apply_shadow(node)
		node.rotation = Vector3(0, 0.0 if unit.is_zombie else PI, 0)
		_unit_nodes[unit.id] = node
	var key := "troll_" + _troll_pose(unit) if unit.is_troll else "zombie"
	if unit.is_soldier():
		# Bentuk baru muncul di puncak animasi naik tingkat.
		var shown := unit.tier - 1 if unit.evolve_timer > Config.EVOLVE_TIME / 2.0 else unit.tier
		key = "soldier%d%s" % [maxi(1, shown), "_gold" if unit.gift_look else ""]
	elif not unit.is_zombie:
		key = ("eating%d" if unit.state == Unit.State.EATING else "customer%d") % (unit.id % 4)
	node.mesh = _meshes[key]
	node.position = unit_world_position(unit, alpha)
	var moved := unit.pos - unit.prev_pos
	var facing := moved
	var walking := moved.length() > 0.05
	# Yang bertarung tetap menghadap lawan walau tergeser sedikit.
	if unit.target != null and (unit.engaged or not walking):
		facing = (unit.target as Unit).pos - unit.pos
	if unit.is_troll and _troll_pose(unit) != "siaga":
		facing = Vector2.DOWN # menghadap kamera supaya kepalannya selalu terlihat
	if facing.length_squared() > 0.0001:
		node.rotation.y = lerp_angle(node.rotation.y, atan2(facing.x, facing.y), minf(1.0, delta * 10))
	var phase := _clock * 9.0 + unit.id * 1.7
	if walking and not unit.engaged:
		node.position.y = absf(sin(phase)) * 0.12
		node.rotation.z = sin(phase) * (0.16 if unit.is_zombie else 0.07)
	else:
		node.rotation.z = 0.0
	var flash: float = maxf(0.0, _attack_flash.get(unit.id, 0.0) - delta * 5.0)
	_attack_flash[unit.id] = flash
	node.rotation.x = sin(flash * PI) * 0.5
	var size := 1.25
	if unit.is_troll:
		size = 1.35
		_update_troll(unit, node)
	if unit.state == Unit.State.MUTATING:
		size *= 1.0 + sin(unit.timer / Config.MUTATE_TIME * PI) * 0.5
	elif unit.state == Unit.State.EATING:
		size *= 1.0 + sin(phase) * 0.04
	if unit.is_soldier():
		size *= 1.0 + (unit.tier - 1) * 0.07
	# Di markas tempatnya sempit, jadi badan sedikit lebih kecil dan tidak membesar saat naik tingkat.
	var in_base := unit.state == Unit.State.IN_BASE
	if in_base:
		size *= 0.85
	if unit.evolve_timer > 0.0:
		size *= 1.0 + sin((1.0 - unit.evolve_timer / Config.EVOLVE_TIME) * PI) * (0.1 if in_base else 0.6)
		node.rotation.y += delta * 12.0
	if unit.gift_timer > 0.0:
		var progress := 1.0 - unit.gift_timer / Config.MUTATE_TIME
		size *= 1.0 + sin(progress * PI) * (0.1 if in_base else 0.7)
		node.position.y += sin(progress * PI) * 0.8
		node.rotation.y += delta * 14.0
	node.scale = Vector3.ONE * size
	_update_bubble(unit, node)
	_update_charge(unit, node)


## Gelembung perisai. Mengecil pada detik terakhir sebagai tanda akan habis.
func _update_bubble(unit: Unit, node: MeshInstance3D) -> void:
	var left := sim.shield_ticks_left(unit)
	if left == 0:
		_clear_bubble(unit.id)
		return
	if not _bubbles.has(unit.id):
		var ball := _add(_bubble_mesh, Vector3.ZERO)
		ball.material_override = _bubble_material
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bubbles[unit.id] = ball
	var bubble: MeshInstance3D = _bubbles[unit.id]
	bubble.position = node.position + Vector3.UP * 0.95
	bubble.scale = Vector3.ONE * (0.75 + 0.25 * minf(1.0, left / 10.0) + sin(_clock * 8.0) * 0.03)


func _clear_bubble(id: int) -> void:
	if _bubbles.has(id):
		(_bubbles[id] as Node).queue_free()
		_bubbles.erase(id)


func _troll_pose(unit: Unit) -> String:
	if unit.timer > 0.0:
		return "ancang"
	# attack_timer mulai dihitung saat aba-aba, jadi hantaman jatuh setelah TROLL_WINDUP.
	if unit.attack_timer > Config.TROLL_SLAM_INTERVAL - Config.TROLL_WINDUP - Config.TROLL_RECOVER:
		return "hantam"
	return "siaga"


## Aba-aba hantaman: kepalan terangkat dan batas area penuh sejak awal, isian merah membesar.
func _update_troll(unit: Unit, node: MeshInstance3D) -> void:
	if unit.timer <= 0.0:
		_clear_warning(unit.id)
		return
	var progress := 1.0 - unit.timer / Config.TROLL_WINDUP
	node.rotation.x = -0.15
	if not _warnings.has(unit.id):
		var root := Node3D.new()
		add_child(root)
		for part in [[_warning_edge, _warning_edge_material], [_warning_fill, _warning_fill_material]]:
			var ring := MeshInstance3D.new()
			ring.mesh = part[0]
			ring.material_override = part[1]
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(ring)
		_warnings[unit.id] = root
	var warning: Node3D = _warnings[unit.id]
	warning.position = Vector3(node.position.x, 0.05, node.position.z)
	(warning.get_child(1) as Node3D).scale = Vector3(maxf(progress, 0.05), 1.0, maxf(progress, 0.05))


func _clear_warning(id: int) -> void:
	if _warnings.has(id):
		(_warnings[id] as Node).queue_free()
		_warnings.erase(id)


func _update_village(delta: float) -> void:
	var phase := sim.phase
	var broken := phase in [GameSim.Phase.COLLAPSED, GameSim.Phase.HIDEOUT, GameSim.Phase.ALL_CLEAR]
	var progress := 1.0
	if broken:
		progress = 0.0
	elif phase == GameSim.Phase.REBUILD:
		progress = clampf(sim.phase_time / Config.REBUILD_TIME, 0.0, 1.0)
	var damage := 1.0 - float(sim.wall_hp) / Config.WALL_HP
	for i in WALL_PIECES:
		var piece := _wall_nodes[i]
		var height := clampf(progress * WALL_PIECES - i, 0.12, 1.0)
		var tilt := 0.0
		if sim.is_village_open():
			# Tembok miring dan turun bertahap sesuai HP.
			height = 1.0 - damage * (0.25 + 0.25 * ((i * 5) % 3) / 2.0)
			tilt = damage * (0.18 if i % 2 == 0 else -0.14)
		piece.scale.y = lerpf(piece.scale.y, height, minf(1.0, delta * 4))
		piece.rotation.x = tilt
	for i in _houses.size():
		var height := clampf(progress * _houses.size() - i + 0.35, 0.35, 1.0)
		_houses[i].scale.y = lerpf(_houses[i].scale.y, height, minf(1.0, delta * 2))
		_houses[i].rotation.z = 0.12 * (1.0 - height)
	var hiding := phase in [GameSim.Phase.COLLAPSED, GameSim.Phase.HIDEOUT, GameSim.Phase.ALL_CLEAR]
	var hidden := phase in [GameSim.Phase.HIDEOUT, GameSim.Phase.ALL_CLEAR]
	var speed := delta * 5.0
	_travel(_cart, BUNKER if hiding else Vector3(Config.CART.x, 0, Config.CART.y - 0.9), speed, hidden)
	_travel(_vendor, BUNKER + Vector3(0, 0, -1) if hiding else VENDOR_SPOT, speed, hidden)
	for i in 2:
		_travel(_grandpas[i], BUNKER + Vector3(0, 0, i + 1.0) if hiding else GRANDPA_POSITIONS[i], speed, hidden)
		if not hiding:
			# Berdiri di atas tembok, termasuk saat tembok rusak atau sedang dibangun.
			_grandpas[i].position.y = GRANDPA_POSITIONS[i].y * _wall_nodes[2 if i == 0 else 6].scale.y
		_grandpa_swing[i] = maxf(0.0, _grandpa_swing[i] - delta * 3.0)
		_grandpas[i].rotation.x = sin(_grandpa_swing[i] * PI) * 0.5
		# Saat santai mereka saling menoleh sehingga wajahnya terlihat; saat melempar menghadap zombie.
		var throwing: bool = _grandpa_stance[i] > 0.0
		_grandpa_stance[i] = maxf(0.0, _grandpa_stance[i] - delta)
		var facing := PI if throwing else (0.45 if i == 0 else -0.45)
		_grandpas[i].rotation.y = lerp_angle(_grandpas[i].rotation.y, facing, minf(1.0, delta * (30.0 if throwing else 10.0)))
		if sim.grandpas_resting():
			_grandpas[i].position.y += absf(sin(_clock * 5 + i)) * 0.35


func _travel(node: Node3D, goal: Vector3, step: float, hidden: bool) -> void:
	node.position = node.position.move_toward(goal, step)
	node.visible = not hidden


func _update_effects(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 3.5)
	camera.h_offset = sin(_clock * 70.0) * _shake * 0.12
	camera.v_offset = cos(_clock * 60.0) * _shake * 0.12
	for i in range(_projectiles.size() - 1, -1, -1):
		var projectile := _projectiles[i]
		projectile.age += delta
		var t: float = (projectile.age - THROW_TURN_TIME) / (Config.THROW_FLIGHT_TICKS * Config.TICK - THROW_TURN_TIME)
		projectile.node.visible = t >= 0.0
		if t < 0.0:
			continue
		if t >= 1.0:
			projectile.node.queue_free()
			_projectiles.remove_at(i)
			continue
		var target: Unit = projectile.target
		var goal := Vector3(target.pos.x, 0.8, target.pos.y)
		projectile.node.position = projectile.from.lerp(goal, t) + Vector3.UP * sin(t * PI) * 2.0
		projectile.node.rotation = Vector3(projectile.age * 14, projectile.age * 9, 0)
	for i in range(_broths.size() - 1, -1, -1):
		var broth := _broths[i]
		broth.age += delta
		var progress: float = broth.age / 0.8
		if progress >= 1.0:
			broth.root.queue_free()
			_broths.remove_at(i)
			continue
		broth.crest.position.z = -Config.ULTI_LENGTH * minf(1.0, progress * 1.3)
		(broth.trail.material_override as StandardMaterial3D).albedo_color.a = 0.55 * (1.0 - progress)
	for i in range(_puffs.size() - 1, -1, -1):
		var puff := _puffs[i]
		puff.age += delta * 2.2
		if puff.age >= 1.0:
			puff.node.queue_free()
			_puffs.remove_at(i)
			continue
		puff.node.scale = Vector3.ONE * puff.size * (0.5 + puff.age * 1.6)
		puff.node.position.y = 0.8 + puff.age * 0.8
		(puff.node.material_override as StandardMaterial3D).albedo_color.a = 0.85 * (1.0 - puff.age)
