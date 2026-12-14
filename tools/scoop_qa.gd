extends SceneTree

func _init() -> void:
	var fx := ScoopFx.new()
	root.add_child(fx)
	fx.play(Vector3.ZERO, 108.0, true, false)
	fx.play(Vector3(1.0, 0.0, 1.0), 72.0, false, true)
	print("SCOOP FX QA OK")
	quit(0)
