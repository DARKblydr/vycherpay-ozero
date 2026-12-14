class_name PlanarReflection
extends Node3D

const REFLECTION_LAYER := 2
const BASE_SIZE := Vector2i(640, 360)

var water_material: ShaderMaterial
var reflection_camera: Camera3D
var reflection_viewport: SubViewport
var plane_y := 0.0
var active := false
var _built := false


func setup(material: ShaderMaterial) -> void:
	water_material = material
	_build()
	set_plane(plane_y, true)


func set_plane(level: float, is_active: bool) -> void:
	plane_y = level
	active = is_active
	if reflection_viewport != null:
		reflection_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if water_material != null:
		water_material.set_shader_parameter("planar_reflection_strength", 0.9 if active else 0.0)


func _build() -> void:
	if _built:
		return
	_built = true

	reflection_viewport = SubViewport.new()
	reflection_viewport.name = "PlanarReflectionViewport"
	reflection_viewport.size = BASE_SIZE
	reflection_viewport.transparent_bg = false
	reflection_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	reflection_viewport.msaa_3d = Viewport.MSAA_DISABLED
	reflection_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	add_child(reflection_viewport)
	reflection_viewport.world_3d = get_viewport().world_3d

	reflection_camera = Camera3D.new()
	reflection_camera.name = "ReflectionCamera"
	reflection_camera.cull_mask = 1
	reflection_camera.current = true
	reflection_viewport.add_child(reflection_camera)

	if water_material != null:
		water_material.set_shader_parameter("planar_reflection_texture", reflection_viewport.get_texture())
		water_material.set_shader_parameter("planar_reflection_strength", 0.0)
		water_material.set_shader_parameter("planar_reflection_flip_x", false)
		water_material.set_shader_parameter("planar_reflection_flip_y", true)


func _process(delta: float) -> void:
	if not active or reflection_camera == null:
		return
	var main_camera := get_viewport().get_camera_3d()
	if main_camera == null:
		return
	_update_viewport_size()
	_update_camera(main_camera)


func _update_viewport_size() -> void:
	if reflection_viewport == null:
		return
	var screen := get_viewport().get_visible_rect().size
	var target := Vector2i(
		maxi(320, int(screen.x * 0.5)),
		maxi(180, int(screen.y * 0.5))
	)
	if reflection_viewport.size != target:
		reflection_viewport.size = target


func _update_camera(main_camera: Camera3D) -> void:
	var cam_xform := main_camera.global_transform
	var pos := cam_xform.origin
	var reflected_pos := Vector3(pos.x, 2.0 * plane_y - pos.y, pos.z)
	var forward := -cam_xform.basis.z
	var up := cam_xform.basis.y
	var reflected_forward := Vector3(forward.x, -forward.y, forward.z).normalized()
	var reflected_up := Vector3(up.x, -up.y, up.z).normalized()
	if reflected_forward.length_squared() < 0.0001 or reflected_up.length_squared() < 0.0001:
		return
	if absf(reflected_forward.dot(reflected_up)) > 0.995:
		reflected_up = Vector3(0.0, 0.0, 1.0)
	reflection_camera.global_transform = Transform3D(
		Basis.looking_at(reflected_forward, reflected_up),
		reflected_pos
	)
	reflection_camera.fov = main_camera.fov
	reflection_camera.near = main_camera.near
	reflection_camera.far = main_camera.far
	reflection_camera.keep_aspect = main_camera.keep_aspect
	reflection_camera.projection = main_camera.projection
	if main_camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		reflection_camera.size = main_camera.size
