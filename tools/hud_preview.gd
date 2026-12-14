extends SceneTree


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		quit(1)
		return
	var game := packed.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._start_game()
	await create_timer(0.5).timeout
	game._apply_level_fields(0)
	game.level_completed = false
	game.drained_announced = false
	game.liters_remaining = game.capacity * 0.4918
	game.total_drained = 6100.0
	game.taps = 23
	game.coins = 1154
	game.bucket_liters = minf(game._scoop_liters(), game.capacity)
	game.city_order_progress = 350.0
	game.combo_system.streak = 4
	game.combo_system.timer = 1.0
	game.ability_system.charge = 24.0
	game.ui.hide_level_complete()
	game._refresh()
	game._update_mechanics_hud()
	print("HUD rates: auto=%.1f refill=%.3f event='%s'" % [game._automation_lps(), game._refill_lps(), game.events.event_title()])
	await create_timer(0.7).timeout
	game.ui.toast_root.modulate.a = 0.0
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	var error := image.save_png("res://ui-mockups/hud-live-1280x720.png")
	if error != OK:
		push_error("Не удалось сохранить HUD-скриншот: %s" % error)
	game.ui.show_toast("Город принял воду! +35 монет")
	await _snap("res://ui-mockups/hud-toast-1280x720.png")
	game.ui.toast_root.modulate.a = 0.0
	game._pause_game()
	await create_timer(0.15).timeout
	await _snap("res://ui-mockups/hud-pause-1280x720.png")
	game._resume_game()
	await create_timer(0.15).timeout
	game._open_shop()
	await create_timer(0.15).timeout
	await _snap("res://ui-mockups/hud-shop-1280x720.png")
	game._close_shop()
	await create_timer(0.15).timeout
	game._show_start_menu()
	await create_timer(0.15).timeout
	await _snap("res://ui-mockups/hud-start-1280x720.png")
	quit(0)


func _snap(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	var error := image.save_png(path)
	if error != OK:
		push_error("Не удалось сохранить скриншот %s: %s" % [path, error])
