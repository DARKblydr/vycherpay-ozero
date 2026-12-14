class_name LakeShape
extends RefCounted

const RIM_RADIUS := 21.5
const FLOOR_RADIUS := 14.0
const FLOOR_Y := -6.0
const RIM_Y := 0.0
const SEGMENTS := 96
## Батиметрия: широкая отмель у кромки и крутой спуск к котловине.
const SHELF_POWER := 1.75
## Север глубже, юг мельче (как у Ладоги: мелкий юг, глубокий север).
const NORTH_DEEP_BIAS := 0.24
const BASIN_RINGS := 20


static func radius_factor(angle: float) -> float:
	var factor := 1.0
	factor += 0.11 * sin(angle * 3.0 + 0.8)
	factor += 0.06 * sin(angle * 5.0 + 2.2)
	factor += 0.035 * sin(angle * 7.0 + 4.1)
	return clampf(factor, 0.78, 1.2)


static func rim_radius(angle: float) -> float:
	return RIM_RADIUS * radius_factor(angle)


static func floor_radius(angle: float) -> float:
	return FLOOR_RADIUS * radius_factor(angle)


static func radius_at(angle: float, t: float) -> float:
	return lerpf(floor_radius(angle), rim_radius(angle), t)


## Относительная глубина в точке (angle, t): 0 — у кромки воды, 1 — дно котловины.
## t = 0 — центр котловины (floor_radius), t = 1 — береговая кромка (rim_radius).
## Асимметрия плавно нарастает от центра к берегу: в центре дно плоское и
## максимально глубокое при любом угле, а ближе к берегу север уходит вниз
## круче, юг остаётся широкой отмелью.
static func depth_factor(angle: float, t: float) -> float:
	var k := clampf(t, 0.0, 1.0)
	var shelf := pow(1.0 - k, SHELF_POWER)
	var skew := 1.0 - NORTH_DEEP_BIAS * sin(angle)
	var bias := lerpf(1.0, skew, smoothstep(0.0, 0.35, k))
	return clampf(shelf * bias, 0.0, 1.0)


## Высота дна (Y) в точке (angle, t): полка у берега, котловина в центре.
## Гарантирует: t = 1 -> RIM_Y, t = 0 -> FLOOR_Y, плавно и без разрывов.
static func lake_floor_height(angle: float, t: float) -> float:
	return lerpf(RIM_Y, FLOOR_Y, depth_factor(angle, t))


## Глубина воды (положительная, в метрах) при полном озере.
static func depth_at(angle: float, t: float) -> float:
	return maxf(0.0, RIM_Y - lake_floor_height(angle, t))


static func _basin_point(angle: float, t: float) -> Vector3:
	var r := radius_at(angle, t)
	return Vector3(cos(angle) * r, lake_floor_height(angle, t), sin(angle) * r)


static func build_basin_mesh(rings := BASIN_RINGS, segments := SEGMENTS) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	for ring in range(rings):
		var t0 := float(ring) / float(rings)
		var t1 := float(ring + 1) / float(rings)
		for index in range(segments):
			var a0 := TAU * float(index) / float(segments)
			var a1 := TAU * float(index + 1) / float(segments)
			var p00 := _basin_point(a0, t0)
			var p01 := _basin_point(a1, t0)
			var p10 := _basin_point(a0, t1)
			var p11 := _basin_point(a1, t1)
			var u0 := a0 / TAU
			var u1 := a1 / TAU
			_add_uv_triangle(surface, p00, Vector2(u0, t0), p10, Vector2(u0, t1), p11, Vector2(u1, t1))
			_add_uv_triangle(surface, p00, Vector2(u0, t0), p11, Vector2(u1, t1), p01, Vector2(u1, t0))

	var center := Vector3(0.0, FLOOR_Y, 0.0)
	for index in range(segments):
		var a0 := TAU * float(index) / float(segments)
		var a1 := TAU * float(index + 1) / float(segments)
		var p0 := _basin_point(a0, 0.0)
		var p1 := _basin_point(a1, 0.0)
		var uv0 := Vector2(cos(a0) * 0.5 + 0.5, sin(a0) * 0.5 + 0.5)
		var uv1 := Vector2(cos(a1) * 0.5 + 0.5, sin(a1) * 0.5 + 0.5)
		_add_uv_triangle(surface, center, Vector2(0.5, 0.5), p1, uv1, p0, uv0)

	surface.generate_normals()
	return surface.commit()


static func build_water_mesh(rings := 10, segments := SEGMENTS) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	for ring in range(rings):
		var r0 := float(ring) / float(rings)
		var r1 := float(ring + 1) / float(rings)
		for index in range(segments):
			var a0 := TAU * float(index) / float(segments)
			var a1 := TAU * float(index + 1) / float(segments)
			var u0 := float(index) / float(segments)
			var u1 := float(index + 1) / float(segments)
			var p00 := Vector3(cos(a0) * rim_radius(a0) * r0, 0.0, sin(a0) * rim_radius(a0) * r0)
			var p01 := Vector3(cos(a1) * rim_radius(a1) * r0, 0.0, sin(a1) * rim_radius(a1) * r0)
			var p10 := Vector3(cos(a0) * rim_radius(a0) * r1, 0.0, sin(a0) * rim_radius(a0) * r1)
			var p11 := Vector3(cos(a1) * rim_radius(a1) * r1, 0.0, sin(a1) * rim_radius(a1) * r1)
			_add_water_vertex(surface, p00, Vector2(u0, r0))
			_add_water_vertex(surface, p10, Vector2(u1, r1))
			_add_water_vertex(surface, p11, Vector2(u1, r1))
			_add_water_vertex(surface, p00, Vector2(u0, r0))
			_add_water_vertex(surface, p11, Vector2(u1, r1))
			_add_water_vertex(surface, p01, Vector2(u1, r0))

	return surface.commit()


static func _add_water_vertex(surface: SurfaceTool, point: Vector3, uv: Vector2) -> void:
	surface.set_normal(Vector3.UP)
	surface.set_uv(uv)
	surface.add_vertex(point)


static func build_sand_ring_mesh(inner_offset := -0.25, outer_offset := 3.4, segments := SEGMENTS) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(segments):
		var a0 := TAU * float(index) / float(segments)
		var a1 := TAU * float(index + 1) / float(segments)
		var inner0 := rim_radius(a0) + inner_offset
		var inner1 := rim_radius(a1) + inner_offset
		var outer0 := rim_radius(a0) + outer_offset
		var outer1 := rim_radius(a1) + outer_offset
		var p00 := Vector3(cos(a0) * inner0, 0.02, sin(a0) * inner0)
		var p01 := Vector3(cos(a1) * inner1, 0.02, sin(a1) * inner1)
		var p10 := Vector3(cos(a0) * outer0, 0.02, sin(a0) * outer0)
		var p11 := Vector3(cos(a1) * outer1, 0.02, sin(a1) * outer1)
		var u0 := a0 / TAU
		var u1 := a1 / TAU
		_add_flat_uv_triangle(surface, p00, Vector2(u0, 0.0), p10, Vector2(u0, 1.0), p11, Vector2(u1, 1.0))
		_add_flat_uv_triangle(surface, p00, Vector2(u0, 0.0), p11, Vector2(u1, 1.0), p01, Vector2(u1, 0.0))
	return surface.commit()


static func build_ground_ring_mesh(inner_offset := 3.2, outer_radius := 70.0, segments := SEGMENTS) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(segments):
		var a0 := TAU * float(index) / float(segments)
		var a1 := TAU * float(index + 1) / float(segments)
		var inner0 := rim_radius(a0) + inner_offset
		var inner1 := rim_radius(a1) + inner_offset
		var p00 := Vector3(cos(a0) * inner0, -0.02, sin(a0) * inner0)
		var p01 := Vector3(cos(a1) * inner1, -0.02, sin(a1) * inner1)
		var p10 := Vector3(cos(a0) * outer_radius, -0.02, sin(a0) * outer_radius)
		var p11 := Vector3(cos(a1) * outer_radius, -0.02, sin(a1) * outer_radius)
		_add_flat_triangle(surface, p00, p10, p11)
		_add_flat_triangle(surface, p00, p11, p01)
	return surface.commit()


static func _add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)


static func _add_uv_triangle(surface: SurfaceTool, a: Vector3, uv_a: Vector2,
		b: Vector3, uv_b: Vector2, c: Vector3, uv_c: Vector2) -> void:
	surface.set_uv(uv_a)
	surface.add_vertex(a)
	surface.set_uv(uv_b)
	surface.add_vertex(b)
	surface.set_uv(uv_c)
	surface.add_vertex(c)


static func _add_flat_uv_triangle(surface: SurfaceTool, a: Vector3, uv_a: Vector2,
		b: Vector3, uv_b: Vector2, c: Vector3, uv_c: Vector2) -> void:
	surface.set_normal(Vector3.UP)
	surface.set_uv(uv_a)
	surface.add_vertex(a)
	surface.set_normal(Vector3.UP)
	surface.set_uv(uv_b)
	surface.add_vertex(b)
	surface.set_normal(Vector3.UP)
	surface.set_uv(uv_c)
	surface.add_vertex(c)


static func _add_flat_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.set_normal(Vector3.UP)
	surface.add_vertex(a)
	surface.set_normal(Vector3.UP)
	surface.add_vertex(b)
	surface.set_normal(Vector3.UP)
	surface.add_vertex(c)
