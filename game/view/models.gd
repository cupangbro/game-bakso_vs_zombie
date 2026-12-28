extends RefCounted
## Model dari bentuk dasar, satu mesh per karakter agar draw call sedikit. Dibuat dengan kode sendiri.
## Pak Bakso, gerobak, Duo Kakek, dan Grumblok mengikuti gambar di docs/concepts/.
## Pelanggan, prajurit, dan zombie mengikuti uraian GDD §18 karena gambarnya belum ada.

const WOOD := Color(0.55, 0.36, 0.2)
const TEAL := Color(0.08, 0.45, 0.4)
const CREAM := Color(0.96, 0.9, 0.76)
const RED := Color(0.8, 0.16, 0.13)
const BLACK := Color(0.1, 0.09, 0.09)
const WHITE_HAIR := Color(0.95, 0.94, 0.9)
const METAL := Color(0.72, 0.74, 0.77)
const SANDAL := Color(0.27, 0.17, 0.12)

static var _material: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.9
	return _material


## parts: Array of [Mesh, Color, Vector3 posisi, rotasi (opsional), Vector3 skala (opsional)]
## Rotasi berupa Vector3 derajat atau Basis. Warna boleh Callable(titik lokal) -> Color untuk motif kain.
static func build(parts: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part in parts:
		var turn: Variant = part[3] if part.size() > 3 else Vector3.ZERO
		var basis: Basis = turn if turn is Basis else Basis.from_euler(turn * PI / 180.0)
		var stretch: Vector3 = part[4] if part.size() > 4 else Vector3.ONE
		var arrays := (part[0] as Mesh).surface_get_arrays(0)
		var offset := vertices.size()
		var source_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var source_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in source_vertices.size():
			vertices.append(basis * (source_vertices[i] * stretch) + part[2])
			normals.append((basis * (source_normals[i] / stretch)).normalized())
			colors.append(part[1].call(source_vertices[i]) if part[1] is Callable else part[1])
		for index in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			indices.append(index + offset)
	var result: Array = []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = vertices
	result[Mesh.ARRAY_NORMAL] = normals
	result[Mesh.ARRAY_COLOR] = colors
	result[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, result)
	mesh.surface_set_material(0, material())
	return mesh


static func box(x: float, y: float, z: float) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(x, y, z)
	return mesh


static func ball(radius: float, squash := 1.0) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0 * squash
	mesh.radial_segments = 12
	mesh.rings = 6
	return mesh


static func tube(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 0
	return mesh


static func ring(radius: float, thickness: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = radius - thickness
	mesh.rings = 20
	mesh.ring_segments = 6
	return mesh


## Bagian lengan atau gagang: tabung dari satu titik ke titik lain.
static func limb(from: Vector3, to: Vector3, start: float, end: float, color: Color) -> Array:
	var along := (to - from).normalized()
	var turn := Basis(Quaternion(Vector3.UP, along))
	return [tube(end, start, from.distance_to(to)), color, (from + to) / 2.0, turn]


## Wajah kartun menghadap +z: mata, alis, hidung, telinga.
static func _face(at: Vector3, size: float, skin: Color, brow: Color) -> Array:
	var parts := [[ball(size * 0.25), skin.lightened(0.06), at + Vector3(0, -0.05, 1.05) * size]]
	for side in [-1.0, 1.0]:
		parts.append([ball(size * 0.21), Color.WHITE, at + Vector3(side * 0.36, 0.22, 0.82) * size])
		parts.append([ball(size * 0.11), BLACK, at + Vector3(side * 0.34, 0.22, 1.0) * size])
		parts.append([ball(size * 0.24), brow, at + Vector3(side * 0.38, 0.55, 0.8) * size,
				Vector3(0, 0, side * -4), Vector3(1.3, 0.4, 0.6)])
		parts.append([ball(size * 0.26), skin, at + Vector3(side * 1.02, 0.0, 0.0) * size])
	return parts


static func _sandals(spread: float, skin: Color) -> Array:
	var parts := []
	for side in [-1.0, 1.0]:
		parts.append([box(0.2, 0.06, 0.36), SANDAL, Vector3(side * spread, 0.03, 0.07)])
		parts.append([ball(0.1, 0.8), skin, Vector3(side * spread, 0.09, 0.12), Vector3.ZERO, Vector3(0.9, 1, 1.4)])
		parts.append([box(0.21, 0.05, 0.08), SANDAL, Vector3(side * spread, 0.16, 0.12)])
	return parts


## Tubuh dasar warga: dipakai pelanggan dan prajurit supaya keduanya tampak orang yang sama.
static func _villager(shirt: Color, trousers: Color, skin: Color) -> Array:
	var head := Vector3(0, 1.1, 0.02)
	var parts := _sandals(0.13, skin)
	parts.append_array(_face(head, 0.27, skin, Color(0.14, 0.1, 0.08)))
	parts.append_array([
		[tube(0.12, 0.1, 0.28), trousers, Vector3(-0.13, 0.27, 0)],
		[tube(0.12, 0.1, 0.28), trousers, Vector3(0.13, 0.27, 0)],
		[ball(0.3), shirt, Vector3(0, 0.62, 0), Vector3.ZERO, Vector3(0.95, 1.0, 0.85)],
		[tube(0.27, 0.29, 0.14), shirt, Vector3(0, 0.44, 0), Vector3.ZERO, Vector3(1, 1, 0.9)],
		[ball(0.27), skin, head, Vector3.ZERO, Vector3(1.05, 1, 1)],
		[ball(0.07, 0.4), Color(0.4, 0.14, 0.11), head + Vector3(0, -0.13, 0.225), Vector3.ZERO, Vector3(1.2, 1, 0.5)],
	])
	return parts


## V04 Pelanggan: empat warga dengan rambut, kulit, dan baju berbeda. Mangkuk hanya saat makan.
static func customer(variant: int, with_bowl := false) -> ArrayMesh:
	var shirts := [Color(0.62, 0.78, 0.2), Color(0.96, 0.72, 0.25), Color(0.35, 0.62, 0.88), Color(0.9, 0.42, 0.5)]
	var skins := [Color(0.88, 0.62, 0.42), Color(0.62, 0.38, 0.24), Color(0.94, 0.72, 0.53), Color(0.76, 0.5, 0.33)]
	var hair := Color(0.13, 0.09, 0.08)
	var shirt: Color = shirts[variant]
	var skin: Color = skins[variant]
	var head := Vector3(0, 1.1, 0.02)
	var parts := _villager(shirt, Color(0.24, 0.26, 0.31), skin)
	for side in [-1.0, 1.0]:
		var elbow := Vector3(side * 0.32, 0.61, 0.12)
		var hand := Vector3(side * 0.14, 0.6, 0.36) if with_bowl else Vector3(side * 0.34, 0.42, 0.16)
		parts.append(limb(Vector3(side * 0.25, 0.78, 0), elbow, 0.1, 0.09, shirt))
		parts.append(limb(elbow, hand, 0.06, 0.06, skin))
	if with_bowl:
		parts.append_array([
			[tube(0.17, 0.09, 0.12), CREAM, Vector3(0, 0.66, 0.42)],
			[tube(0.18, 0.18, 0.03), RED, Vector3(0, 0.72, 0.42)],
			[ball(0.05), Color(0.68, 0.58, 0.5), Vector3(-0.05, 0.75, 0.42)],
			[ball(0.05), Color(0.68, 0.58, 0.5), Vector3(0.06, 0.75, 0.42)],
		])
	match variant:
		0: # rambut pendek
			parts.append([ball(0.29, 0.85), hair, head + Vector3(0, 0.08, -0.06)])
		1: # rambut ikal
			for i in 7:
				parts.append([ball(0.13), hair, head + Vector3(cos(i * TAU / 7) * 0.19, 0.2, sin(i * TAU / 7) * 0.17 - 0.05)])
			parts.append([ball(0.18), hair, head + Vector3(0, 0.24, -0.05)])
			parts.append([ball(0.24), hair, head + Vector3(0, 0.05, -0.1)])
		2: # topi caping
			parts.append([ball(0.28, 0.8), hair, head + Vector3(0, 0.05, -0.05)])
			parts.append([tube(0.02, 0.46, 0.24), Color(0.87, 0.71, 0.42), head + Vector3(0, 0.3, -0.02)])
		3: # rambut dicepol
			parts.append([ball(0.29, 0.9), hair, head + Vector3(0, 0.08, -0.06)])
			parts.append([ball(0.13), hair, head + Vector3(0, 0.36, -0.12)])
			parts.append([ring(0.13, 0.04), Color(1.0, 0.8, 0.2), head + Vector3(0, 0.3, -0.1)])
	return build(parts)


## P01 Prajurit biasa: helm bulat, kain pelindung, pedang dan tameng kayu.
## Versi emas adalah tampilan kosmetik gift; statistiknya sama.
## P01 Prajurit biasa, P02 Prajurit besi (silver/biru), P03 Berserker (coklat/hijau, lebih lebar).
## Tampilan emas dari gift hanya mengganti warna; senjata tetap menunjukkan tingkatnya.
static func soldier(tier: int, golden: bool) -> ArrayMesh:
	var skin := Color(0.88, 0.62, 0.42)
	var armor: Color = [Color(0.82, 0.3, 0.18), Color(0.74, 0.78, 0.84), Color(0.42, 0.26, 0.15)][tier - 1]
	var cloth: Color = [Color(0.82, 0.66, 0.44), Color(0.2, 0.38, 0.72), Color(0.3, 0.55, 0.24)][tier - 1]
	var blade: Color = [Color(0.88, 0.74, 0.5), Color(0.9, 0.94, 1.0), Color(0.8, 0.84, 0.86)][tier - 1]
	if golden:
		armor = Color(1.0, 0.78, 0.18)
		cloth = cloth.lerp(Color(0.95, 0.9, 0.7), 0.6)
		blade = Color(1.0, 0.95, 0.7)
	var head := Vector3(0, 1.1, 0.02)
	var parts := _villager(cloth, Color(0.4, 0.27, 0.17), skin)
	parts.append_array([
		[tube(0.29, 0.31, 0.3), armor, Vector3(0, 0.62, 0.01), Vector3.ZERO, Vector3(1, 1, 0.92)],
		[tube(0.33, 0.33, 0.07), WOOD, Vector3(0, 0.45, 0), Vector3.ZERO, Vector3(1, 1, 0.92)],
		[ball(0.07), CREAM, Vector3(0, 0.65, 0.29), Vector3.ZERO, Vector3(1, 1, 0.5)],
		[ball(0.14, 0.7), armor, Vector3(-0.3, 0.82, 0)],
		[ball(0.14, 0.7), armor, Vector3(0.3, 0.82, 0)],
		# Helm bulat seperti mangkuk terbalik dengan bakso di puncaknya.
		[ball(0.31, 0.8), armor, head + Vector3(0, 0.12, -0.04)],
		[tube(0.31, 0.35, 0.06), armor.darkened(0.25), head + Vector3(0, 0.12, -0.03), Vector3(-8, 0, 0)],
		[ball(0.1), CREAM, head + Vector3(0, 0.4, -0.05)],
		limb(Vector3(0.32, 0.78, 0), Vector3(0.42, 0.62, 0.22), 0.09, 0.07, cloth),
		[ball(0.08), skin, Vector3(0.43, 0.62, 0.26)],
		limb(Vector3(-0.32, 0.78, 0), Vector3(-0.42, 0.62, 0.2), 0.09, 0.07, cloth),
	])
	if tier == 3:
		# Kapak mainan besar, bahu tebal, dan ikat kepala hijau tanpa tameng.
		parts.append_array([
			limb(Vector3(0.42, 0.4, 0.12), Vector3(0.48, 1.35, 0.62), 0.05, 0.05, WOOD),
			[tube(0.36, 0.36, 0.09), blade, Vector3(0.48, 1.24, 0.6), Vector3(0, 0, 90), Vector3(1, 1, 0.8)],
			[tube(0.12, 0.12, 0.13), armor, Vector3(0.48, 1.24, 0.58), Vector3(0, 0, 90)],
			[ball(0.08), skin, Vector3(-0.43, 0.62, 0.24)],
			[ball(0.21, 0.75), armor, Vector3(-0.36, 0.84, 0)],
			[ball(0.21, 0.75), armor, Vector3(0.36, 0.84, 0)],
			[tube(0.36, 0.37, 0.08), cloth.lightened(0.15), head + Vector3(0, 0.1, -0.03), Vector3(-8, 0, 0)],
		])
		for side in [-1.0, 1.0]:
			parts.append([tube(0.01, 0.07, 0.22), CREAM, head + Vector3(side * 0.31, 0.27, -0.04), Vector3(0, 0, side * -40)])
	else:
		# Pedang di tangan kanan, tameng di tangan kiri.
		var length := 0.86 if tier == 1 else 1.0
		parts.append_array([
			limb(Vector3(0.43, 0.6, 0.2), Vector3(0.46, 0.95, length), 0.055 if tier == 1 else 0.07, 0.04, blade),
			[box(0.26, 0.06, 0.08), WOOD, Vector3(0.435, 0.68, 0.34), Vector3(-60, 0, 0)],
			[tube(0.24, 0.24, 0.06), WOOD if tier == 1 else cloth, Vector3(-0.42, 0.62, 0.28), Vector3(90, 0, 0)],
			[ring(0.26, 0.05), armor, Vector3(-0.42, 0.62, 0.3), Vector3(90, 0, 0)],
			[ball(0.07), armor, Vector3(-0.42, 0.62, 0.33)],
		])
	if tier == 2:
		# Jambul biru dan pelindung kaki.
		parts.append([box(0.06, 0.16, 0.4), cloth, head + Vector3(0, 0.38, -0.08)])
		for side in [-1.0, 1.0]:
			parts.append([ball(0.12), armor, Vector3(side * 0.15, 0.24, 0.08), Vector3.ZERO, Vector3(1, 1.3, 0.8)])
	return build(parts)


## Z01 Cungkring: kepala bentuk pir hijau mint, baju kodok garis jingga, kaki kecil panjang.
static func zombie() -> ArrayMesh:
	var mint := Color(0.5, 0.84, 0.6)
	var orange := Color(0.95, 0.52, 0.14)
	var stripes := func(at: Vector3) -> Color:
		return CREAM if posmod(roundi(atan2(at.x, at.z) / TAU * 16.0), 2) == 0 else orange
	var overalls := tube(0.2, 0.25, 0.42)
	overalls.radial_segments = 16
	var head := Vector3(0, 1.2, 0.04)
	var parts := [
		limb(Vector3(-0.1, 0.5, 0), Vector3(-0.13, 0.06, 0), 0.06, 0.05, mint),
		limb(Vector3(0.1, 0.5, 0), Vector3(0.13, 0.06, 0), 0.06, 0.05, mint),
		[ball(0.11, 0.6), Color(0.36, 0.28, 0.34), Vector3(-0.13, 0.05, 0.05), Vector3.ZERO, Vector3(1, 1, 1.5)],
		[ball(0.11, 0.6), Color(0.36, 0.28, 0.34), Vector3(0.13, 0.05, 0.05), Vector3.ZERO, Vector3(1, 1, 1.5)],
		[overalls, stripes, Vector3(0, 0.66, 0)],
		[box(0.06, 0.24, 0.03), orange, Vector3(-0.11, 0.9, 0.17), Vector3(-12, 0, 0)],
		[box(0.06, 0.24, 0.03), orange, Vector3(0.11, 0.9, 0.17), Vector3(-12, 0, 0)],
		[ball(0.19), mint, Vector3(0, 0.86, 0)],
		# Kepala pir: bawah lebar, atas kecil dengan sehelai daun.
		[ball(0.31), mint, head, Vector3.ZERO, Vector3(1.05, 0.95, 1)],
		[ball(0.2), mint, head + Vector3(0, 0.26, -0.02), Vector3.ZERO, Vector3(1, 1.1, 1)],
		limb(head + Vector3(0, 0.42, -0.02), head + Vector3(0.03, 0.56, -0.02), 0.03, 0.02, WOOD),
		[ball(0.1), Color(0.42, 0.62, 0.2), head + Vector3(0.12, 0.54, -0.02), Vector3(0, 0, 28), Vector3(1.2, 0.35, 0.7)],
		[ball(0.1), Color.WHITE, head + Vector3(-0.13, 0.08, 0.25)],
		[ball(0.135), Color.WHITE, head + Vector3(0.12, 0.1, 0.24)],
		[ball(0.045), BLACK, head + Vector3(-0.11, 0.07, 0.34)],
		[ball(0.045), BLACK, head + Vector3(0.14, 0.08, 0.365)],
		[ball(0.11, 0.6), Color(0.25, 0.2, 0.28), head + Vector3(0, -0.13, 0.27), Vector3.ZERO, Vector3(1.2, 1, 0.5)],
		[box(0.06, 0.07, 0.03), CREAM, head + Vector3(0.05, -0.1, 0.325)],
	]
	for side in [-1.0, 1.0]:
		parts.append(limb(Vector3(side * 0.2, 0.84, 0), Vector3(side * 0.27, 0.8, 0.5), 0.055, 0.05, mint))
		parts.append([ball(0.08), mint, Vector3(side * 0.27, 0.78, 0.54)])
		parts.append([ball(0.09), mint.darkened(0.12), head + Vector3(side * 0.32, 0, -0.02)])
	return build(parts)


## Giant Troll Grumblok: batu ungu, lumut di bahu, hidung bulat, alis batu, lengan besar.
## Pose: "siaga", "ancang" (satu kepalan terangkat), "hantam" (kepalan menancap di depan).
static func troll(pose := "siaga") -> ArrayMesh:
	var stone := Color(0.52, 0.33, 0.62)
	var dark := stone.darkened(0.25)
	var moss := Color(0.62, 0.76, 0.16)
	var black := Color(0.1, 0.08, 0.12)
	var parts := [
		[box(0.55, 0.6, 0.6), dark, Vector3(-0.45, 0.3, 0)],
		[box(0.55, 0.6, 0.6), dark, Vector3(0.45, 0.3, 0)],
		[ball(1.05, 0.95), stone, Vector3(0, 1.45, 0)],
		[ball(0.62, 0.9), stone, Vector3(0, 2.45, 0.35)],
		[ball(0.24), Color(0.8, 0.55, 0.75), Vector3(0, 2.38, 0.98)],
		[ball(0.14), Color(1.0, 0.9, 0.4), Vector3(-0.27, 2.6, 0.82)],
		[ball(0.14), Color(1.0, 0.9, 0.4), Vector3(0.27, 2.6, 0.82)],
		[ball(0.06), black, Vector3(-0.25, 2.6, 0.95)],
		[ball(0.06), black, Vector3(0.25, 2.6, 0.95)],
		[box(0.45, 0.16, 0.3), dark, Vector3(-0.3, 2.82, 0.78), Vector3(0, 0, -16)],
		[box(0.45, 0.16, 0.3), dark, Vector3(0.3, 2.82, 0.78), Vector3(0, 0, 16)],
		[box(0.5, 0.1, 0.1), black, Vector3(0, 2.1, 0.9)],
		[box(0.1, 0.18, 0.1), Color.WHITE, Vector3(-0.16, 2.16, 0.94)],
		[box(0.1, 0.18, 0.1), Color.WHITE, Vector3(0.16, 2.16, 0.94)],
		[ball(0.62, 0.65), moss, Vector3(-0.88, 2.15, 0)],
		[ball(0.62, 0.65), moss, Vector3(0.88, 2.15, 0)],
		[ball(0.4, 0.5), moss, Vector3(0, 1.93, 0.75)],
		# Mahkota batu dengan retakan lava.
		[tube(0.3, 0.55, 0.45), dark, Vector3(0, 3.05, 0.2)],
		[tube(0.12, 0.26, 0.4), stone.darkened(0.1), Vector3(-0.42, 2.98, 0.2), Vector3(0, 0, 18)],
		[tube(0.12, 0.26, 0.4), stone.darkened(0.1), Vector3(0.42, 2.98, 0.2), Vector3(0, 0, -18)],
		[tube(0.2, 0.2, 0.04), Color(1.0, 0.55, 0.1), Vector3(0, 3.28, 0.2)],
		[box(0.09, 0.4, 0.06), Color(1.0, 0.55, 0.1), Vector3(0.06, 3.05, 0.62), Vector3(-30, 0, 14)],
		# Ikat pinggang dan cawat.
		[tube(1.0, 0.95, 0.2), Color(0.88, 0.35, 0.16), Vector3(0, 0.98, 0)],
		[tube(0.46, 0.26, 0.6), CREAM, Vector3(0, 0.68, 0.93), Vector3.ZERO, Vector3(1, 1, 0.2)],
		[tube(0.26, 0.34, 1.3), stone, Vector3(-1.2, 1.4, 0.25), Vector3(-20, 0, -10)],
		[ball(0.46), dark, Vector3(-1.3, 0.72, 0.5)],
	]
	match pose:
		"ancang":
			parts.append([tube(0.4, 0.3, 1.2), stone, Vector3(1.4, 2.5, 0.1), Vector3(0, 0, -38)])
			parts.append([ball(0.78), stone.lightened(0.25), Vector3(1.95, 3.2, 0.2)])
		"hantam":
			parts.append([tube(0.28, 0.34, 1.5), stone, Vector3(0.95, 1.2, 0.95), Vector3(-50, 0, 0)])
			parts.append([ball(0.78), stone.lightened(0.25), Vector3(0.95, 0.5, 1.6)])
		_:
			parts.append([tube(0.26, 0.34, 1.3), stone, Vector3(1.2, 1.4, 0.25), Vector3(-20, 0, 10)])
			parts.append([ball(0.46), dark, Vector3(1.3, 0.72, 0.5)])
	return build(parts)


## V01 Pak Bakso Klasik: peci hitam, kumis tebal, celemek teal, syal oranye, mangkuk, dan sendok kuah.
static func vendor() -> ArrayMesh:
	var skin := Color(0.9, 0.57, 0.33)
	var trousers := Color(0.33, 0.2, 0.13)
	var orange := Color(0.96, 0.47, 0.08)
	var head := Vector3(0, 1.36, 0.06)
	var parts := _sandals(0.19, skin)
	parts.append_array(_face(head, 0.34, skin, BLACK))
	parts.append_array([
		[tube(0.19, 0.16, 0.36), trousers, Vector3(-0.19, 0.34, 0)],
		[tube(0.19, 0.16, 0.36), trousers, Vector3(0.19, 0.34, 0)],
		[ball(0.44), CREAM, Vector3(0, 0.78, 0), Vector3.ZERO, Vector3(1, 0.95, 0.9)],
		[ball(0.43), TEAL, Vector3(0, 0.76, 0.06), Vector3.ZERO, Vector3(0.82, 0.92, 0.9)],
		[tube(0.41, 0.47, 0.3), TEAL, Vector3(0, 0.52, 0.02)],
		[tube(0.44, 0.44, 0.07), TEAL.darkened(0.25), Vector3(0, 0.67, 0.02)],
		[box(0.3, 0.17, 0.04), TEAL.darkened(0.2), Vector3(0.05, 0.53, 0.46)],
		[tube(0.2, 0.3, 0.14), orange, Vector3(0, 1.09, 0.04)],
		[ball(0.08), orange, Vector3(0, 1.03, 0.36)],
		[tube(0.09, 0.02, 0.24), orange, Vector3(-0.09, 0.92, 0.42), Vector3(-12, 0, -24)],
		[tube(0.09, 0.02, 0.24), orange, Vector3(0.09, 0.92, 0.42), Vector3(-12, 0, 24)],
		[ball(0.34), skin, head, Vector3.ZERO, Vector3(1.08, 1, 1)],
		[ball(0.33), BLACK, head + Vector3(0, 0.05, -0.06), Vector3.ZERO, Vector3(1.05, 1, 1)],
		[tube(0.27, 0.32, 0.26), BLACK, head + Vector3(0, 0.36, -0.05), Vector3(-10, 0, 0)],
		[ball(0.1, 0.8), Color(0.55, 0.12, 0.1), head + Vector3(0, -0.17, 0.27)],
		[ball(0.14), BLACK, head + Vector3(-0.12, -0.09, 0.33), Vector3(0, 0, -14), Vector3(1.2, 0.42, 0.5)],
		[ball(0.14), BLACK, head + Vector3(0.12, -0.09, 0.33), Vector3(0, 0, 14), Vector3(1.2, 0.42, 0.5)],
		# Tangan kiri di gambar: mangkuk bakso.
		limb(Vector3(-0.34, 1.0, 0), Vector3(-0.56, 0.86, 0.22), 0.17, 0.15, CREAM),
		limb(Vector3(-0.54, 0.87, 0.2), Vector3(-0.56, 0.86, 0.5), 0.1, 0.09, skin),
		[ball(0.11), skin, Vector3(-0.56, 0.84, 0.54)],
		[tube(0.25, 0.13, 0.18), CREAM, Vector3(-0.56, 0.99, 0.56)],
		[tube(0.265, 0.26, 0.04), RED, Vector3(-0.56, 1.09, 0.56)],
		[tube(0.23, 0.23, 0.02), Color(0.8, 0.62, 0.3), Vector3(-0.56, 1.115, 0.56)],
		[ball(0.075), Color(0.72, 0.62, 0.52), Vector3(-0.64, 1.14, 0.56)],
		[ball(0.075), Color(0.72, 0.62, 0.52), Vector3(-0.49, 1.14, 0.5)],
		[ball(0.075), Color(0.72, 0.62, 0.52), Vector3(-0.53, 1.14, 0.66)],
		[ball(0.04), Color(0.35, 0.65, 0.2), Vector3(-0.6, 1.18, 0.6)],
		# Tangan satunya mengangkat sendok kuah.
		limb(Vector3(0.34, 1.0, 0), Vector3(0.6, 0.92, 0.1), 0.17, 0.15, CREAM),
		limb(Vector3(0.58, 0.9, 0.1), Vector3(0.66, 1.2, 0.18), 0.1, 0.09, skin),
		[ball(0.11), skin, Vector3(0.66, 1.24, 0.2)],
		limb(Vector3(0.68, 1.06, 0.22), Vector3(0.6, 1.72, 0.18), 0.03, 0.03, METAL),
		[ball(0.17), METAL, Vector3(0.58, 1.82, 0.2), Vector3.ZERO, Vector3(1, 1, 0.55)],
		[ball(0.12), METAL.darkened(0.3), Vector3(0.58, 1.82, 0.26), Vector3.ZERO, Vector3(1, 1, 0.4)],
	])
	return build(parts)


## V02 Brontol (pendek, bulat, lurik jingga) dan V03 Jebrag (tinggi, kurus, membawa baskom).
static func grandpa(short: bool) -> ArrayMesh:
	return _brontol() if short else _jebrag()


static func _brontol() -> ArrayMesh:
	var skin := Color(0.93, 0.58, 0.36)
	var orange := Color(0.92, 0.45, 0.1)
	var brown := Color(0.45, 0.22, 0.12)
	var plum := Color(0.4, 0.1, 0.27)
	var lurik := func(at: Vector3) -> Color:
		return brown if posmod(roundi(atan2(at.x, at.z) / TAU * 32.0), 2) == 0 else orange
	var plaid := func(at: Vector3) -> Color:
		var line := posmod(roundi(atan2(at.x, at.z) / TAU * 32.0), 4) == 0 or absf(at.y) < 0.03
		return Color(0.82, 0.6, 0.66) if line else plum
	var body := ball(0.5)
	body.radial_segments = 32
	body.rings = 10
	var hem := tube(0.44, 0.46, 0.2)
	hem.radial_segments = 32
	var sarong := tube(0.44, 0.4, 0.36)
	sarong.radial_segments = 32
	sarong.rings = 5
	var head := Vector3(0, 1.3, 0.05)
	var parts := _sandals(0.19, skin)
	parts.append_array(_face(head, 0.33, skin, WHITE_HAIR))
	parts.append_array([
		[sarong, plaid, Vector3(0, 0.33, 0)],
		[hem, lurik, Vector3(0, 0.55, 0)],
		[body, lurik, Vector3(0, 0.76, 0), Vector3.ZERO, Vector3(1, 0.82, 0.95)],
		[tube(0.19, 0.24, 0.1), brown, Vector3(0, 1.08, 0.03)],
		[ball(0.035), Color(1.0, 0.65, 0.3), Vector3(0, 0.95, 0.44)],
		[ball(0.035), Color(1.0, 0.65, 0.3), Vector3(0, 0.8, 0.48)],
		[ball(0.035), Color(1.0, 0.65, 0.3), Vector3(0, 0.65, 0.47)],
		[ball(0.33), skin, head, Vector3.ZERO, Vector3(1.08, 1, 1)],
		# Rambut putih hanya di samping dan belakang.
		[ball(0.17), WHITE_HAIR, head + Vector3(-0.3, 0.08, -0.1)],
		[ball(0.17), WHITE_HAIR, head + Vector3(0.3, 0.08, -0.1)],
		[ball(0.2), WHITE_HAIR, head + Vector3(-0.15, 0.02, -0.24)],
		[ball(0.2), WHITE_HAIR, head + Vector3(0.15, 0.02, -0.24)],
		# Kacamata bundar dan kumis melengkung.
		[ring(0.105, 0.025), BLACK, head + Vector3(-0.125, 0.06, 0.35), Vector3(90, 0, 0)],
		[ring(0.105, 0.025), BLACK, head + Vector3(0.125, 0.06, 0.35), Vector3(90, 0, 0)],
		[ball(0.15), WHITE_HAIR, head + Vector3(-0.13, -0.12, 0.32), Vector3(0, 0, 16), Vector3(1.2, 0.45, 0.5)],
		[ball(0.15), WHITE_HAIR, head + Vector3(0.13, -0.12, 0.32), Vector3(0, 0, -16), Vector3(1.2, 0.45, 0.5)],
		[ball(0.055), WHITE_HAIR, head + Vector3(-0.31, -0.1, 0.3)],
		[ball(0.055), WHITE_HAIR, head + Vector3(0.31, -0.1, 0.3)],
		# Satu tangan di pinggang, satu mengangkat sandal.
		limb(Vector3(-0.4, 0.98, 0), Vector3(-0.68, 0.75, 0.02), 0.16, 0.14, orange.darkened(0.12)),
		limb(Vector3(-0.68, 0.74, 0.02), Vector3(-0.5, 0.58, 0.18), 0.09, 0.09, skin),
		limb(Vector3(0.4, 0.98, 0), Vector3(0.68, 0.95, 0.12), 0.16, 0.14, orange.darkened(0.12)),
		limb(Vector3(0.67, 0.93, 0.12), Vector3(0.7, 1.22, 0.2), 0.09, 0.09, skin),
		[ball(0.11), skin, Vector3(0.7, 1.26, 0.2)],
		[ball(0.2), RED, Vector3(0.72, 1.5, 0.2), Vector3(0, 0, -8), Vector3(0.72, 1.4, 0.22)],
		[box(0.04, 0.24, 0.04), BLACK, Vector3(0.67, 1.56, 0.26), Vector3(0, 0, -28)],
		[box(0.04, 0.24, 0.04), BLACK, Vector3(0.78, 1.55, 0.26), Vector3(0, 0, 20)],
	])
	return build(parts)


static func _jebrag() -> ArrayMesh:
	var skin := Color(0.58, 0.33, 0.2)
	var shirt := Color(0.06, 0.62, 0.66)
	var navy := Color(0.13, 0.13, 0.3)
	var yellow := Color(0.98, 0.76, 0.08)
	var curls := Color(0.74, 0.72, 0.7)
	var noken := Color(0.85, 0.67, 0.4)
	# Rajutan jaring: simpul terang dan lubang gelap berselang-seling.
	var net := func(at: Vector3) -> Color:
		var column := roundi(atan2(at.x, at.z) / TAU * 20.0)
		var row := roundi(acos(clampf(at.y / 0.25, -1.0, 1.0)) / PI * 9.0)
		return noken.lightened(0.15) if posmod(column + row, 2) == 0 else noken.darkened(0.6)
	var bag := ball(0.25)
	bag.radial_segments = 20
	bag.rings = 8
	var head := Vector3(0, 1.72, 0.05)
	var parts := _sandals(0.18, skin)
	parts.append_array(_face(head, 0.25, skin, WHITE_HAIR))
	parts.append_array([
		[tube(0.06, 0.06, 0.14), skin, Vector3(-0.18, 0.2, 0)],
		[tube(0.06, 0.06, 0.14), skin, Vector3(0.18, 0.2, 0)],
		[ball(0.22), navy, Vector3(-0.17, 0.5, 0), Vector3(0, 0, -6), Vector3(0.95, 1.35, 0.95)],
		[ball(0.22), navy, Vector3(0.17, 0.5, 0), Vector3(0, 0, 6), Vector3(0.95, 1.35, 0.95)],
		[tube(0.24, 0.31, 0.56), shirt, Vector3(0, 1.05, 0)],
		[ball(0.25, 0.7), shirt, Vector3(0, 1.31, 0)],
		[tube(0.302, 0.312, 0.07), Color(0.75, 0.9, 0.85), Vector3(0, 0.85, 0)],
		[ball(0.03), noken, Vector3(0, 1.22, 0.27)],
		[ball(0.03), noken, Vector3(0, 1.05, 0.285)],
		[tube(0.09, 0.09, 0.2), skin, Vector3(0, 1.48, 0.02)],
		[ball(0.25), skin, head, Vector3.ZERO, Vector3(0.98, 1.12, 1)],
		[ball(0.09), Color(0.98, 0.95, 0.9), head + Vector3(0, -0.13, 0.2), Vector3.ZERO, Vector3(1.3, 0.6, 0.6)],
		[ball(0.1), WHITE_HAIR, head + Vector3(0, -0.075, 0.245), Vector3.ZERO, Vector3(1.4, 0.35, 0.5)],
		[tube(0.1, 0.0, 0.3), WHITE_HAIR, head + Vector3(0, -0.36, 0.18), Vector3(10, 0, 0)],
		# Ikat kepala kuning dengan simpul di samping.
		[tube(0.255, 0.265, 0.1), yellow, head + Vector3(0, 0.17, 0), Vector3(-8, 0, 0)],
		[tube(0.02, 0.08, 0.24), yellow, head + Vector3(0.33, 0.02, -0.08), Vector3(0, 0, 24)],
		[tube(0.02, 0.07, 0.2), yellow, head + Vector3(0.38, 0.1, -0.1), Vector3(0, 0, 62)],
		# Satu tangan menyangga baskom, satu di pinggang.
		limb(Vector3(-0.22, 1.3, 0), Vector3(-0.44, 1.18, 0.08), 0.13, 0.13, shirt),
		limb(Vector3(-0.43, 1.18, 0.08), Vector3(-0.58, 1.08, 0.12), 0.07, 0.07, skin),
		limb(Vector3(-0.58, 1.08, 0.12), Vector3(-0.58, 1.55, 0.14), 0.07, 0.06, skin),
		[ball(0.12, 0.6), skin, Vector3(-0.58, 1.6, 0.14)],
		[tube(0.42, 0.29, 0.3), METAL, Vector3(-0.6, 1.79, 0.14), Vector3(0, 0, 6)],
		[ring(0.46, 0.06), METAL.lightened(0.3), Vector3(-0.615, 1.94, 0.14), Vector3(0, 0, 6)],
		[tube(0.38, 0.38, 0.02), METAL.darkened(0.35), Vector3(-0.615, 1.94, 0.14), Vector3(0, 0, 6)],
		limb(Vector3(0.22, 1.3, 0), Vector3(0.44, 1.14, 0), 0.13, 0.13, shirt),
		limb(Vector3(0.43, 1.15, 0), Vector3(0.56, 0.98, 0), 0.07, 0.06, skin),
		limb(Vector3(0.56, 0.98, 0), Vector3(0.32, 0.84, 0.1), 0.06, 0.06, skin),
		# Tas noken di pinggang dan talinya di dada.
		[bag, net, Vector3(-0.32, 0.68, 0.2), Vector3.ZERO, Vector3(0.95, 1.1, 0.75)],
		[ring(0.2, 0.05), noken.darkened(0.2), Vector3(-0.32, 0.87, 0.2), Vector3.ZERO, Vector3(1, 1, 0.8)],
		limb(Vector3(-0.34, 0.86, 0.32), Vector3(-0.08, 1.42, 0.2), 0.045, 0.04, noken),
	])
	for i in 9:
		var angle := PI + (i - 4) * 0.42
		parts.append([ball(0.12), curls, head + Vector3(sin(angle) * 0.24, 0.24 - absf(i - 4) * 0.02, cos(angle) * 0.24)])
	for i in 6:
		parts.append([ball(0.13), curls, head + Vector3(sin(i * TAU / 6) * 0.15, 0.33, cos(i * TAU / 6) * 0.13)])
	parts.append([ball(0.14), curls, head + Vector3(0, 0.38, 0)])
	return build(parts)


## Gerobak dari konsep A: atap pelana teal, lis krem bergelombang, etalase, roda teal, motif ayam jago.
static func cart() -> ArrayMesh:
	var wood := Color(0.66, 0.36, 0.14)
	var tire := Color(0.17, 0.14, 0.13)
	var glass := Color(0.78, 0.87, 0.87)
	var meat := Color(0.68, 0.58, 0.5)
	var parts := [
		[box(2.2, 0.62, 0.86), TEAL, Vector3(0, 0.78, 0)],
		[box(2.0, 0.56, 0.04), RED, Vector3(0, 0.78, 0.44)],
		[box(1.9, 0.47, 0.05), CREAM, Vector3(0, 0.78, 0.45)],
		[box(2.34, 0.1, 1.0), wood, Vector3(0, 1.13, 0)],
		[box(2.3, 0.08, 0.94), wood, Vector3(0, 0.45, 0)],
		[box(0.1, 0.42, 0.1), wood, Vector3(-0.95, 0.22, 0.3)],
		[box(0.1, 0.42, 0.1), wood, Vector3(-0.95, 0.22, -0.3)],
		limb(Vector3(-1.1, 1.05, 0.34), Vector3(-1.55, 1.08, 0.34), 0.06, 0.06, wood),
		limb(Vector3(-1.1, 1.05, -0.34), Vector3(-1.55, 1.08, -0.34), 0.06, 0.06, wood),
		[box(0.22, 0.34, 0.16), CREAM, Vector3(-1.32, 0.98, 0.34)],
		[box(0.23, 0.05, 0.17), RED, Vector3(-1.32, 0.95, 0.34)],
		# Motif mangkuk dan ayam jago.
		[tube(0.34, 0.17, 0.27), RED, Vector3(-0.42, 0.76, 0.46), Vector3.ZERO, Vector3(1, 1, 0.16)],
		[tube(0.31, 0.15, 0.22), Color(1.0, 0.97, 0.9), Vector3(-0.42, 0.75, 0.47), Vector3.ZERO, Vector3(1, 1, 0.18)],
		[ball(0.07), RED, Vector3(-0.48, 0.78, 0.52)],
		[ball(0.08), BLACK, Vector3(-0.36, 0.76, 0.52)],
		[ball(0.03), TEAL, Vector3(-0.48, 0.95, 0.48), Vector3.ZERO, Vector3(0.7, 2, 0.5)],
		[ball(0.03), TEAL, Vector3(-0.38, 0.95, 0.48), Vector3.ZERO, Vector3(0.7, 2, 0.5)],
		# Panci dan botol saus.
		[tube(0.33, 0.33, 0.3), METAL, Vector3(-0.62, 1.33, 0.08)],
		[ring(0.36, 0.05), METAL.lightened(0.25), Vector3(-0.62, 1.47, 0.08)],
		[ball(0.31, 0.35), METAL.lightened(0.15), Vector3(-0.62, 1.48, 0.08)],
		[ball(0.06), BLACK, Vector3(-0.62, 1.62, 0.08)],
		[tube(0.05, 0.06, 0.2), Color(0.2, 0.1, 0.07), Vector3(-0.14, 1.28, 0.32)],
		[tube(0.05, 0.06, 0.2), RED, Vector3(0.0, 1.28, 0.32)],
		[tube(0.05, 0.06, 0.2), Color(0.95, 0.5, 0.1), Vector3(0.14, 1.28, 0.32)],
		# Etalase: bakso di atas, mi dan sayur di bawah.
		[box(0.8, 0.5, 0.56), glass, Vector3(0.68, 1.42, -0.05)],
		[box(0.88, 0.06, 0.64), wood, Vector3(0.68, 1.68, -0.05)],
		[box(0.84, 0.05, 0.05), wood, Vector3(0.68, 1.42, 0.25)],
		[ball(0.12, 0.7), Color(0.98, 0.82, 0.3), Vector3(0.5, 1.26, 0.24)],
		[ball(0.12, 0.7), Color(0.35, 0.65, 0.2), Vector3(0.8, 1.26, 0.24)],
	]
	for x in [-1.05, 1.05]:
		for z in [-0.72, 0.0]:
			parts.append([box(0.08, 1.2, 0.08), wood, Vector3(x, 1.7, z)])
	for i in 5:
		parts.append([ball(0.09), meat, Vector3(0.4 + i * 0.14, 1.78, 0.02)])
		parts.append([ball(0.09), meat, Vector3(0.4 + i * 0.14, 1.78, 0.18)])
	# Atap digeser ke belakang supaya isi meja terlihat dari kamera.
	for side in [-1.0, 1.0]:
		parts.append([box(2.7, 0.07, 0.68), TEAL, Vector3(0, 2.5, -0.38 + side * 0.28), Vector3(side * 32, 0, 0)])
		for i in 7:
			parts.append([box(0.03, 0.08, 0.68), TEAL.darkened(0.3), Vector3(-1.2 + i * 0.4, 2.51, -0.38 + side * 0.28), Vector3(side * 32, 0, 0)])
	parts.append([tube(0.09, 0.09, 2.85), wood, Vector3(0, 2.72, -0.38), Vector3(0, 0, 90)])
	parts.append([box(2.6, 0.14, 0.04), CREAM, Vector3(0, 2.24, 0.16)])
	for i in 9:
		var x := -1.16 + i * 0.29
		parts.append([ball(0.155), RED, Vector3(x, 2.17, 0.15), Vector3.ZERO, Vector3(1, 0.8, 0.15)])
		parts.append([ball(0.14), CREAM, Vector3(x, 2.19, 0.17), Vector3.ZERO, Vector3(1, 0.75, 0.15)])
	for z in [-0.52, 0.56]:
		var hub := Vector3(0.55, 0.5, z)
		parts.append([ring(0.5, 0.09), tire, hub, Vector3(90, 0, 0)])
		parts.append([ring(0.42, 0.07), TEAL.lightened(0.1), hub, Vector3(90, 0, 0)])
		for i in 4:
			parts.append([box(0.74, 0.05, 0.05), TEAL.lightened(0.1), hub, Vector3(0, 0, i * 45)])
		parts.append([tube(0.09, 0.09, 0.14), wood, hub, Vector3(90, 0, 0)])
	return build(parts)


static func table() -> ArrayMesh:
	return build([
		[tube(0.36, 0.36, 0.08), Color(0.8, 0.6, 0.38), Vector3(0, 0.5, 0)],
		[tube(0.07, 0.1, 0.5), WOOD, Vector3(0, 0.25, 0)],
		[tube(0.17, 0.1, 0.12), Color.WHITE, Vector3(0, 0.6, 0)],
		[ball(0.07), Color(0.6, 0.4, 0.3), Vector3(0, 0.66, 0)],
	])


## Rumah kampung beratap tajug bertingkat: empat sisi, landai di bawah dan curam di atas.
static func house(wall: Color, roof: Color) -> ArrayMesh:
	var trim := roof.darkened(0.25)
	var parts := [
		[box(2.1, 0.16, 2.0), Color(0.7, 0.66, 0.6), Vector3(0, 0.08, 0)],
		[box(1.6, 1.15, 1.45), wall, Vector3(0, 0.72, -0.1)],
		[_four_sided(0.95, 1.75, 0.5), roof, Vector3(0, 1.52, 0), Vector3(0, 45, 0)],
		[_four_sided(0.95, 0.98, 0.07), trim, Vector3(0, 1.8, 0), Vector3(0, 45, 0)],
		[_four_sided(0.12, 0.85, 0.85), roof.lightened(0.08), Vector3(0, 2.25, 0), Vector3(0, 45, 0)],
		[ball(0.13), trim, Vector3(0, 2.72, 0)],
		[box(0.42, 0.85, 0.05), WOOD, Vector3(0, 0.6, 0.64)],
		[ball(0.04), METAL, Vector3(0.13, 0.6, 0.68)],
	]
	for side in [-1.0, 1.0]:
		parts.append([box(0.32, 0.38, 0.05), WOOD, Vector3(side * 0.52, 0.8, 0.64)])
		parts.append([box(0.22, 0.28, 0.06), Color(1.0, 0.88, 0.55), Vector3(side * 0.52, 0.8, 0.65)])
		parts.append([tube(0.06, 0.07, 1.2), WOOD, Vector3(side * 0.92, 0.7, 0.9)])
		# Pot tanaman di teras.
		parts.append([tube(0.14, 0.1, 0.2), Color(0.75, 0.38, 0.22), Vector3(side * 0.62, 0.26, 0.95)])
		parts.append([ball(0.19), Color(0.3, 0.6, 0.3), Vector3(side * 0.62, 0.48, 0.95)])
	return build(parts)


static func _four_sided(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := tube(top, bottom, height)
	mesh.radial_segments = 4
	return mesh


static func tree() -> ArrayMesh:
	return build([
		[tube(0.14, 0.2, 0.9), WOOD, Vector3(0, 0.45, 0)],
		[ball(0.75), Color(0.2, 0.5, 0.28), Vector3(0, 1.4, 0)],
		[ball(0.5), Color(0.27, 0.6, 0.32), Vector3(0.2, 2.0, 0.1)],
	])


static func coconut_palm() -> ArrayMesh:
	var parts := [
		limb(Vector3.ZERO, Vector3(0.12, 1.2, 0), 0.17, 0.13, WOOD.lightened(0.12)),
		limb(Vector3(0.12, 1.15, 0), Vector3(0.35, 2.4, 0), 0.13, 0.1, WOOD.lightened(0.12)),
	]
	for i in 3:
		parts.append([ball(0.13), Color(0.5, 0.62, 0.25), Vector3(0.35, 2.3, 0) + Vector3(0.16, 0, 0).rotated(Vector3.UP, i * TAU / 3)])
	for i in 7:
		# Pelepah: naik sedikit dari pucuk lalu merunduk.
		var turn := i * TAU / 7
		var middle := Vector3(0.35, 2.4, 0) + Vector3(0.6, 0.22, 0).rotated(Vector3.UP, turn)
		var green := Color(0.24, 0.56, 0.28) if i % 2 == 0 else Color(0.3, 0.64, 0.3)
		for piece in [[Vector3(0.35, 2.4, 0), middle, 0.1, 0.17],
				[middle, Vector3(0.35, 2.4, 0) + Vector3(1.15, -0.2, 0).rotated(Vector3.UP, turn), 0.17, 0.03]]:
			parts.append(limb(piece[0], piece[1], piece[2], piece[3], green))
	return build(parts)


static func wall_piece() -> ArrayMesh:
	return build([
		[box(1.24, 1.2, 0.7), Color(0.72, 0.6, 0.48), Vector3(0, 0.6, 0)],
		[box(0.45, 0.3, 0.74), Color(0.8, 0.68, 0.55), Vector3(-0.32, 1.35, 0)],
		[box(0.45, 0.3, 0.74), Color(0.8, 0.68, 0.55), Vector3(0.32, 1.35, 0)],
	])


static func thrown_item(kind: int) -> ArrayMesh:
	match kind:
		0: # sandal
			return build([[box(0.26, 0.08, 0.6), RED, Vector3.ZERO],
				[box(0.28, 0.12, 0.08), BLACK, Vector3(0, 0.06, 0.08)]])
		1: # gayung
			return build([[tube(0.24, 0.2, 0.3), Color(0.95, 0.3, 0.35), Vector3.ZERO],
				[box(0.08, 0.08, 0.5), Color(0.95, 0.3, 0.35), Vector3(0, 0.1, 0.4)]])
		2: # piring
			return build([[tube(0.36, 0.2, 0.08), Color.WHITE, Vector3.ZERO]])
	return build([[tube(0.4, 0.28, 0.24), METAL, Vector3.ZERO],
			[tube(0.35, 0.35, 0.02), METAL.darkened(0.35), Vector3(0, 0.12, 0)]]) # baskom
