class_name ScoopFx
extends Node3D

const MAX_EFFECTS := 24
var _active := 0


func play(point: Vector3, amount: float, critical: bool, golden := false) -> void:
	if _active >= MAX_EFFECTS:
		return
	_active += 1
	var color := Color(0.45, 0.86, 1.0, 0.9)
	if golden:
		color = Color(1.0, 0.78, 0.28, 0.95)
	if critical:
		color = Color(0.9, 0.97, 1.0, 1.0)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.28
	torus.outer_radius = 0.48
	torus.rings = 28
	torus.ring_segments = 8
	ring.mesh = torus
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	ring.material_override = material
	ring.position = point + Vector3(0.0, 0.03, 0.0)
	ring.scale = Vector3(0.45, 1.0, 0.45)
	add_child(ring)
	var ring_tween := create_tween()
	ring_tween.set_parallel(true)
	ring_tween.tween_property(ring, "scale", Vector3(2.4 if critical else 1.7, 1.0, 2.4 if critical else 1.7), 0.55)
	ring_tween.tween_property(material, "albedo_color:a", 0.0, 0.55)
	ring_tween.chain().tween_callback(func() -> void:
		ring.queue_free()
		_active = maxi(0, _active - 1)
	)

	var label := Label3D.new()
	label.text = ("КРИТ! " if critical else "") + "+%d л" % int(round(amount))
	label.font_size = 64 if critical else 48
	label.pixel_size = 0.008
	label.modulate = color
	label.outline_modulate = Color(0.03, 0.08, 0.12, 0.95)
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = point + Vector3(0.0, 0.8, 0.0)
	add_child(label)
	var label_tween := create_tween()
	label_tween.set_parallel(true)
	label_tween.tween_property(label, "position", label.position + Vector3(0.0, 1.2, 0.0), 0.75)
	label_tween.tween_property(label, "modulate:a", 0.0, 0.75)
	label_tween.chain().tween_callback(func() -> void:
		label.queue_free()
	)
