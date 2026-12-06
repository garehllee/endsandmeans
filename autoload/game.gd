extends Node

# ---------------------------------------------------------------- signals
signal line_logged(timestamp: String, text: String, kind: String)
signal open_window_requested(scene: PackedScene, pos: Vector2)

# Generic world switching (replaces the per-window signals).
signal world_opened(id: String, params: Dictionary)
signal world_closed(id: String, result: Dictionary)

signal flag_changed(flag: StringName, value: bool)
signal clear_unethical_requested   # the notebook exploit window was clicked
signal game_started                # the landing screen was clicked through

# ---------------------------------------------------------------- state
var active_world := "sandbox"      # which world currently takes input
var active_player: Node2D = null
var input_locked := false          # true during cutscenes
var started := false               # past the landing screen (stays true across restarts)
var elapsed := 0.0
var flags := {}                    # story flags only; use has_flag / set_flag
var seen := {}                     # one-time lines (say_once), kept apart from flags
var intro_done := false
var is_moving := false
var last_move_time := 0.0
var idle_logged := false
var candidates: Array = []
var active_interactable: Node = null

const IDLE_SECONDS := 15.0
var _last_pick := {}
var _world_stack: Array[String] = []

func _ready() -> void:
	_add_wasd()

# W A S D move too, everywhere the arrow keys do (the rooms and every
# minigame read the ui_ arrow actions). By physical key, so it's the same
# place on any keyboard layout.
func _add_wasd() -> void:
	for pair in [["ui_up", KEY_W], ["ui_left", KEY_A], ["ui_down", KEY_S], ["ui_right", KEY_D]]:
		var e := InputEventKey.new()
		e.physical_keycode = pair[1]
		InputMap.action_add_event(pair[0], e)

func _process(delta: float) -> void:
	elapsed += delta
	if intro_done and not is_moving and not idle_logged \
			and elapsed - last_move_time > IDLE_SECONDS:
		idle_logged = true
		say_random("idle")
	_update_active_interactable()

# ---------------------------------------------------------------- notepad lines
func timestamp() -> String:
	var s := int(elapsed)
	return "%d:%02d" % [floori(s / 60.0), s % 60]

# Set while writing a line that tells what the player did in an exploit, so
# the notebook exploit's eraser can cover it (lines written inside an exploit
# count without it).
var telling := false

# Explore mode sets this while it puts a run together, so the notepad
# doesn't fill up with everything it skips over.
var quiet := false

# Write a fixed line. kind is "thought" or "action".
func say(text: String, kind := "thought") -> void:
	if quiet:
		return
	line_logged.emit(timestamp(), text, kind)

# Write a random line from data/lines.json, filling in {placeholders}.
func say_random(key: String, vars := {}, kind := "thought") -> void:
	var text := pick(key)
	if text != "":
		say(text.format(vars), kind)

# Same, but only the first time (story beats).
func say_once(key: String, vars := {}, kind := "thought") -> void:
	if seen.has(key):
		return
	seen[key] = true
	say_random(key, vars, kind)

func pick(key: String) -> String:
	var options := Lines.options(key)
	if options.is_empty():
		push_warning("No lines for key: " + key)
		return ""
	if options.size() == 1:
		return options[0]
	var last: String = _last_pick.get(key, "")
	var fresh: Array[String] = options.filter(func(o: String): return o != last)
	var choice: String = fresh.pick_random() if not fresh.is_empty() else options[0]
	_last_pick[key] = choice
	return choice

# ---------------------------------------------------------------- flags
func has_flag(f: StringName) -> bool:
	return flags.get(f, false)

func set_flag(f: StringName, value := true) -> void:
	if flags.get(f, false) == value:
		return
	flags[f] = value
	flag_changed.emit(f, value)

# ---------------------------------------------------------------- worlds
# The stack makes nesting automatic: closing "analysis" returns to "library",
# closing "library" returns to "sandbox".
func open_world(id: String, params := {}) -> void:
	if id == active_world:
		return
	_world_stack.append(active_world)
	active_world = id
	world_opened.emit(id, params)

func close_world(result := {}) -> void:
	if _world_stack.is_empty():
		push_warning("close_world() called with no world open")
		return
	var closed := active_world
	active_world = _world_stack.pop_back()
	world_closed.emit(closed, result)

# ---------------------------------------------------------------- interactables
func register_candidate(i: Node) -> void:
	if not candidates.has(i):
		candidates.append(i)

func unregister_candidate(i: Node) -> void:
	candidates.erase(i)
	if active_interactable == i:
		active_interactable = null

func _update_active_interactable() -> void:
	var player := active_player
	var best: Node = null
	if player:
		var best_d := INF
		for c in candidates:
			if c.get_viewport() != player.get_viewport():
				continue
			var d: float = c.global_position.distance_squared_to(player.global_position)
			if d < best_d:
				best_d = d
				best = c
	if best == active_interactable:
		return
	if active_interactable:
		active_interactable.set_active(false)
	active_interactable = best
	if best:
		best.set_active(true)

# Leaving the landing screen: the clock starts from here.
func start_game() -> void:
	started = true
	elapsed = 0.0
	last_move_time = 0.0
	game_started.emit()

# ---------------------------------------------------------------- new run
# Starts over from the beginning. The save file (endings seen, exploits
# unlocked) is kept.
func restart() -> void:
	flags.clear()
	seen.clear()
	_last_pick.clear()
	_world_stack.clear()
	active_world = "sandbox"
	active_player = null
	active_interactable = null
	candidates.clear()
	input_locked = false
	intro_done = false
	is_moving = false
	idle_logged = false
	elapsed = 0.0
	last_move_time = 0.0
	Ethics.reset()
	Music.reset()
	Audio.stop_all_loops()
	get_tree().reload_current_scene()
