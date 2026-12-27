extends RefCounted
## Model sementara dari bentuk dasar, satu mesh per karakter agar draw call sedikit.
## Dibuat dengan kode sendiri; akan diganti aset GLB setelah gaya visual dipilih.

const SKIN := Color(0.93, 0.72, 0.53)
const WOOD := Color(0.55, 0.36, 0.2)

static var _material: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.9
	return _material


## parts: Array of [Mesh, Color, Vector3 posisi, Vector3 rotasi derajat (opsional)]
static func build(parts: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part in parts:
		var rotation: Vector3 = part[3] if part.size() > 3 else Vector3.ZERO
		var basis := Basis.from_euler(rotation * PI / 180.0)
		var arrays := (part[0] as Mesh).surface_get_arrays(0)
		var offset := vertices.size()
		var source_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var source_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in source_vertices.size():
			vertices.append(basis * source_vertices[i] + part[2])
			normals.append(basis * source_normals[i])
			colors.append(part[1])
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


static func _person(shirt: Color, trousers: Color, width := 0.27, height := 0.6) -> Array:
	return [
		[box(0.14, 0.34, 0.16), trousers, Vector3(-0.12, 0.17, 0)],
		[box(0.14, 0.34, 0.16), trousers, Vector3(0.12, 0.17, 0)],
		[tube(width * 0.8, width, height), shirt, Vector3(0, 0.34 + height / 2, 0)],
		[ball(0.25), SKIN, Vector3(0, 0.54 + height, 0)],
		[ball(0.045), Color(0.12, 0.1, 0.1), Vector3(-0.09, 0.58 + height, 0.22)],
		[ball(0.045), Color(0.12, 0.1, 0.1), Vector3(0.09, 0.58 + height, 0.22)],
	]


static func customer(variant: int) -> ArrayMesh:
	var shirts := [Color(0.62, 0.8, 0.25), Color(0.95, 0.75, 0.3), Color(0.45, 0.7, 0.9), Color(0.9, 0.5, 0.55)]
	var parts := _person(shirts[variant], Color(0.25, 0.27, 0.32))
	parts.append([ball(0.26, 0.7), Color(0.15, 0.11, 0.1), Vector3(0, 1.24, -0.04)])
	return build(parts)


static func soldier(golden: bool) -> ArrayMesh:
	var armor := Color(1.0, 0.8, 0.2) if golden else Color(0.85, 0.35, 0.22)
	var parts := _person(armor, Color(0.4, 0.27, 0.17), 0.34, 0.62)
	parts.append([ball(0.3, 0.8), armor.darkened(0.2), Vector3(0, 1.3, -0.03)])
	parts.append([tube(0.0, 0.08, 0.25), Color(0.98, 0.95, 0.85), Vector3(0, 1.62, 0)])
	parts.append([box(0.08, 0.08, 0.75), Color(0.85, 0.72, 0.5), Vector3(0.4, 0.8, 0.35)])
	parts.append([box(0.3, 0.07, 0.07), WOOD, Vector3(0.4, 0.8, 0.08)])
	return build(parts)


static func zombie() -> ArrayMesh:
	var mint := Color(0.55, 0.85, 0.62)
	return build([
		[box(0.13, 0.42, 0.14), Color(0.88, 0.5, 0.18), Vector3(-0.12, 0.21, 0)],
		[box(0.13, 0.42, 0.14), Color(0.88, 0.5, 0.18), Vector3(0.12, 0.21, 0)],
		[tube(0.2, 0.26, 0.5), Color(0.95, 0.6, 0.25), Vector3(0, 0.66, 0)],
		[ball(0.3), mint, Vector3(0, 1.12, 0)],
		[ball(0.2), mint, Vector3(0, 1.38, 0)],
		[ball(0.09), Color.WHITE, Vector3(-0.12, 1.2, 0.25)],
		[ball(0.12), Color.WHITE, Vector3(0.12, 1.2, 0.24)],
		[ball(0.04), Color(0.1, 0.1, 0.1), Vector3(-0.12, 1.2, 0.33)],
		[ball(0.04), Color(0.1, 0.1, 0.1), Vector3(0.12, 1.2, 0.35)],
		[box(0.1, 0.1, 0.55), mint, Vector3(-0.27, 0.82, 0.25)],
		[box(0.1, 0.1, 0.55), mint, Vector3(0.27, 0.82, 0.25)],
	])


## Giant Troll Grumblok: batu ungu, lumut di bahu, hidung bulat, alis batu, lengan besar.
## Pose: "siaga", "ancang" (satu kepalan terangkat), "hantam" (kepalan menancap di depan).
static func troll(pose := "siaga") -> ArrayMesh:
	var stone := Color(0.52, 0.4, 0.68)
	var dark := stone.darkened(0.25)
	var moss := Color(0.42, 0.65, 0.3)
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
		[ball(0.5, 0.6), moss, Vector3(-0.85, 2.15, 0)],
		[ball(0.5, 0.6), moss, Vector3(0.85, 2.15, 0)],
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


static func vendor() -> ArrayMesh:
	var parts := _person(Color(0.1, 0.55, 0.55), Color(0.35, 0.25, 0.2), 0.36, 0.62)
	parts.append([box(0.5, 0.6, 0.06), Color(0.98, 0.94, 0.82), Vector3(0, 0.62, 0.32)])
	parts.append([tube(0.24, 0.27, 0.14), Color(0.98, 0.94, 0.82), Vector3(0, 1.42, 0)])
	return build(parts)


static func grandpa(short: bool) -> ArrayMesh:
	var shirt := Color(0.95, 0.55, 0.2) if short else Color(0.15, 0.7, 0.72)
	var lower := Color(0.45, 0.22, 0.42) if short else Color(0.14, 0.2, 0.4)
	var height := 0.5 if short else 0.85
	var parts := _person(shirt, lower, 0.42 if short else 0.24, height)
	var head := 0.54 + height
	var white := Color(0.95, 0.95, 0.93)
	if short:
		parts.append([box(0.34, 0.07, 0.08), white, Vector3(0, head - 0.07, 0.24)])
		parts.append([tube(0.43, 0.4, 0.3), lower, Vector3(0, 0.35, 0)])
		parts.append([ball(0.26, 0.5), white, Vector3(0, head + 0.12, -0.05)])
	else:
		parts.append([tube(0.12, 0.0, 0.4), white, Vector3(0, head - 0.32, 0.18)])
		parts.append([tube(0.265, 0.265, 0.1), Color(0.95, 0.8, 0.25), Vector3(0, head + 0.12, 0)])
	return build(parts)


static func cart() -> ArrayMesh:
	var teal := Color(0.12, 0.6, 0.6)
	return build([
		[box(2.0, 0.7, 0.9), WOOD, Vector3(0, 0.75, 0)],
		[box(2.1, 0.12, 1.0), teal, Vector3(0, 1.14, 0)],
		[box(0.08, 1.3, 0.08), WOOD, Vector3(-0.95, 1.75, -0.4)],
		[box(0.08, 1.3, 0.08), WOOD, Vector3(0.95, 1.75, -0.4)],
		[box(2.4, 0.1, 0.8), teal, Vector3(0, 2.4, -0.4), Vector3(12, 0, 0)],
		[tube(0.32, 0.32, 0.4), Color(0.75, 0.77, 0.8), Vector3(-0.5, 1.4, 0)],
		[ball(0.13), Color(0.6, 0.4, 0.3), Vector3(0.2, 1.3, 0.1)],
		[ball(0.13), Color(0.6, 0.4, 0.3), Vector3(0.45, 1.3, 0.1)],
		[ball(0.13), Color(0.6, 0.4, 0.3), Vector3(0.7, 1.3, 0.1)],
		[tube(0.32, 0.32, 0.1), Color(0.2, 0.18, 0.17), Vector3(-1.0, 0.32, 0.3), Vector3(0, 0, 90)],
		[tube(0.32, 0.32, 0.1), Color(0.2, 0.18, 0.17), Vector3(1.0, 0.32, 0.3), Vector3(0, 0, 90)],
	])


static func table() -> ArrayMesh:
	return build([
		[tube(0.36, 0.36, 0.08), Color(0.8, 0.6, 0.38), Vector3(0, 0.5, 0)],
		[tube(0.07, 0.1, 0.5), WOOD, Vector3(0, 0.25, 0)],
		[tube(0.17, 0.1, 0.12), Color.WHITE, Vector3(0, 0.6, 0)],
		[ball(0.07), Color(0.6, 0.4, 0.3), Vector3(0, 0.66, 0)],
	])


static func house(wall: Color, roof: Color) -> ArrayMesh:
	return build([
		[box(1.7, 1.3, 1.6), wall, Vector3(0, 0.65, 0)],
		[tube(0.0, 1.55, 1.0), roof, Vector3(0, 1.8, 0), Vector3(0, 18, 0)],
		[box(0.45, 0.8, 0.05), WOOD, Vector3(0, 0.4, 0.82)],
	])


static func tree() -> ArrayMesh:
	return build([
		[tube(0.14, 0.2, 0.9), WOOD, Vector3(0, 0.45, 0)],
		[ball(0.75), Color(0.2, 0.5, 0.28), Vector3(0, 1.4, 0)],
		[ball(0.5), Color(0.27, 0.6, 0.32), Vector3(0.2, 2.0, 0.1)],
	])


static func wall_piece() -> ArrayMesh:
	return build([
		[box(1.24, 1.2, 0.7), Color(0.72, 0.6, 0.48), Vector3(0, 0.6, 0)],
		[box(0.45, 0.3, 0.74), Color(0.8, 0.68, 0.55), Vector3(-0.32, 1.35, 0)],
		[box(0.45, 0.3, 0.74), Color(0.8, 0.68, 0.55), Vector3(0.32, 1.35, 0)],
	])


static func thrown_item(kind: int) -> ArrayMesh:
	match kind:
		0: # sandal
			return build([[box(0.26, 0.08, 0.6), Color(0.2, 0.45, 0.9), Vector3.ZERO],
				[box(0.28, 0.12, 0.08), Color(0.95, 0.95, 0.95), Vector3(0, 0.06, 0.08)]])
		1: # gayung
			return build([[tube(0.24, 0.2, 0.3), Color(0.95, 0.3, 0.35), Vector3.ZERO],
				[box(0.08, 0.08, 0.5), Color(0.95, 0.3, 0.35), Vector3(0, 0.1, 0.4)]])
		2: # piring
			return build([[tube(0.36, 0.2, 0.08), Color.WHITE, Vector3.ZERO]])
	return build([[tube(0.4, 0.28, 0.24), Color(0.3, 0.8, 0.5), Vector3.ZERO]]) # baskom
