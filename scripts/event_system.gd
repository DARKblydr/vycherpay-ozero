class_name LakeEventSystem
extends Node

signal event_started(event: Dictionary)
signal event_ended

const EVENTS_PATH := "res://data/events.json"

var events: Array = []
var active: Dictionary = {}
var time_left := 0.0
var cooldown := 20.0

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_load_events()
	cooldown = _rng.randf_range(18.0, 30.0)
	set_process(true)


func _process(delta: float) -> void:
	if active.is_empty():
		cooldown -= delta
		if cooldown <= 0.0:
			_start_random()
		return

	time_left -= delta
	if time_left <= 0.0:
		_finish_event()


func _load_events() -> void:
	var file := FileAccess.open(EVENTS_PATH, FileAccess.READ)
	if file == null:
		push_error("Не удалось открыть события: %s" % EVENTS_PATH)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("events.json должен содержать объект")
		return
	var list: Variant = parsed.get("events", [])
	if typeof(list) == TYPE_ARRAY:
		events = list


func _start_random() -> void:
	if events.is_empty():
		cooldown = 30.0
		return

	var total_weight := 0
	for item in events:
		total_weight += maxi(1, int(item.get("weight", 1)))
	var roll := _rng.randi_range(1, total_weight)
	var chosen: Dictionary = events[0]
	for item in events:
		roll -= maxi(1, int(item.get("weight", 1)))
		if roll <= 0:
			chosen = item
			break

	if events.size() > 1 and not active.is_empty() and str(chosen.get("id", "")) == str(active.get("id", "")):
		_start_random()
		return

	active = chosen.duplicate()
	time_left = maxf(10.0, float(active.get("duration", 60.0)))
	event_started.emit(active)


func _finish_event() -> void:
	active = {}
	cooldown = _rng.randf_range(25.0, 45.0)
	event_ended.emit()


func refill_multiplier() -> float:
	return float(active.get("refill_mult", 1.0)) if not active.is_empty() else 1.0


func coin_multiplier() -> float:
	return float(active.get("coin_mult", 1.0)) if not active.is_empty() else 1.0


func auto_multiplier() -> float:
	return float(active.get("auto_mult", 1.0)) if not active.is_empty() else 1.0


func city_multiplier() -> float:
	return float(active.get("city_mult", 1.0)) if not active.is_empty() else 1.0


func event_title() -> String:
	return str(active.get("title", "")) if not active.is_empty() else ""


func event_description() -> String:
	return str(active.get("description", "")) if not active.is_empty() else ""


func seconds_left() -> float:
	return maxf(0.0, time_left)
