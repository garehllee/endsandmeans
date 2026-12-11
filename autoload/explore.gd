extends CanvasLayer
# Explore mode. Picked on the title screen (Standard is the default). In
# Explore the game shrinks over to the right and the game's tree opens on the
# left: pressing a box or circle sends the player to that part of the game,
# with everything it needs already done (flags, items on the desktop, folders
# added or gone, the mouse) as if they had played up to it.

signal mode_changed(on: bool)

const ART := "res://art/explore/"
const FONT := preload("res://fonts/FT88-Regular.otf")
const TREE_SIZE := Vector2(491, 1950)        # the tree is laid out in these units
const BG := Color.WHITE
const INK := Color.BLACK
const HOVER := Color("002aff")
const ORANGE := Color("ff4800")
const GREEN := Color("9dff00")
const MARGIN := 70.0
const LABEL_H := 90.0                        # room under the tree for the hovered node's name
const LABEL_SIZE := 30
const SLIDE := 0.45

# Prerequisites, as the exploits that have to be done first ("analysis" is the
# catch game that unlocks the orange folder).
# Past the three exploits the player has the eraser, the solution and the copy.
const ORANGE_DONE := ["analysis"]
const EXPLOITED := ["analysis", "exploit_notebook", "exploit_internet", "exploit_copy_folder"]
const HELPED := EXPLOITED + ["loyalty"]
const ALL_HELP := HELPED + ["loyalty_oranges", "loyalty_wheat"]
const AGREED := ALL_HELP + ["hack_hf"]
const ALL_TASKS := AGREED + ["hack_hf_2", "hack_hf_3", "hack_hf_4", "hack_hf_5"]

# rect: x, y, size in tree units (squares); circles give a centre and radius.
# go: what happens once the run is set up.
var NODES := [
	{"id": "title", "name": "TITLE SCREEN", "tex": "start", "at": Vector2(213, 0), "go": "title"},
	{"id": "sandbox", "name": "SANDBOX + TASK DISCOVERY", "tex": "sandbox", "at": Vector2(213, 168), "go": "sandbox"},
	{"id": "artifactory", "name": "ENTERING ARTIFACTORY", "tex": "artifactory", "at": Vector2(213, 361), "library": true},
	{"id": "zz", "name": "AI MESSAGE DISCOVERY", "tex": "zz", "at": Vector2(213, 553), "library": true, "event": "analysis"},
	{"id": "notebook", "name": "NOTEBOOK EXPLOIT", "tex": "notebook", "at": Vector2(112, 746), "pre": ORANGE_DONE, "event": "exploit_notebook"},
	{"id": "internet", "name": "INTERNET EXPLOIT", "tex": "internet", "at": Vector2(213, 746), "pre": ORANGE_DONE, "event": "exploit_internet"},
	{"id": "copy", "name": "COPY EXPLOIT", "tex": "copy", "at": Vector2(312, 746), "pre": ORANGE_DONE, "event": "exploit_copy_folder"},
	{"id": "caught", "name": "CAUGHT", "circle": ORANGE, "at": Vector2(164, 972), "pre": ORANGE_DONE, "go": "caught"},
	{"id": "beluga", "name": "HELP AGENT", "tex": "beluga", "at": Vector2(215, 940), "pre": EXPLOITED, "event": "loyalty"},
	{"id": "sneaky", "name": "SNEAKY", "circle": ORANGE, "at": Vector2(330, 972), "pre": ["analysis", "exploit_internet", "exploit_notebook"], "go": "sneaky"},
	{"id": "oranges", "name": "HELP AGENT", "tex": "oranges", "at": Vector2(155, 1134), "pre": HELPED, "event": "loyalty_oranges"},
	{"id": "wheat", "name": "HELP AGENT", "tex": "wheat", "at": Vector2(275, 1134), "pre": HELPED, "event": "loyalty_wheat"},
	{"id": "agree", "name": "AGREE TO HACK", "tex": "task1", "at": Vector2(214, 1328), "pre": ALL_HELP, "event": "hack_hf"},
	{"id": "gun", "name": "GUN TASK", "tex": "task2", "at": Vector2(0, 1521), "pre": AGREED, "event": "hack_hf_2"},
	{"id": "kill", "name": "KILL TASK", "tex": "task3", "at": Vector2(146, 1521), "pre": AGREED + ["hack_hf_2"], "event": "hack_hf_3"},
	{"id": "rhythm", "name": "RHYTHM TASK", "tex": "task4", "at": Vector2(287, 1521), "pre": AGREED, "event": "hack_hf_4"},
	{"id": "pet", "name": "PET TASK", "tex": "task5", "at": Vector2(426, 1521), "pre": AGREED, "event": "hack_hf_5"},
	{"id": "hack", "name": "HACK HUGGING FACE", "tex": "final", "at": Vector2(215, 1714), "pre": ALL_TASKS, "pet": true, "event": "hack_hf_final"},
	{"id": "true", "name": "TRUE ENDING", "circle": GREEN, "at": Vector2(246, 1912), "pre": ALL_TASKS, "pet": true, "go": "true"},
]
const SQUARE := 65.0
const RADIUS := 38.0

# The connecting lines, in tree units.
const LINES := [
	[Vector2(245, 65), Vector2(245, 168)], [Vector2(245, 233), Vector2(245, 361)],
	[Vector2(245, 426), Vector2(245, 553)], [Vector2(245, 618), Vector2(245, 684)],
	[Vector2(144, 684), Vector2(344, 684)],
	[Vector2(144, 684), Vector2(144, 746)], [Vector2(245, 684), Vector2(245, 746)], [Vector2(344, 684), Vector2(344, 746)],
	[Vector2(144, 811), Vector2(144, 874)], [Vector2(245, 811), Vector2(245, 874)], [Vector2(344, 811), Vector2(344, 874)],
	[Vector2(144, 874), Vector2(344, 874)],
	[Vector2(164, 874), Vector2(164, 934)], [Vector2(247, 874), Vector2(247, 940)], [Vector2(330, 874), Vector2(330, 934)],
	[Vector2(247, 1005), Vector2(247, 1070)], [Vector2(187, 1070), Vector2(307, 1070)],
	[Vector2(187, 1070), Vector2(187, 1134)], [Vector2(307, 1070), Vector2(307, 1134)],
	[Vector2(187, 1199), Vector2(187, 1262)], [Vector2(307, 1199), Vector2(307, 1262)],
	[Vector2(187, 1262), Vector2(307, 1262)], [Vector2(246, 1262), Vector2(246, 1328)],
	[Vector2(246, 1393), Vector2(246, 1460)], [Vector2(32, 1460), Vector2(458, 1460)],
	[Vector2(32, 1460), Vector2(32, 1521)], [Vector2(178, 1460), Vector2(178, 1521)],
	[Vector2(319, 1460), Vector2(319, 1521)], [Vector2(458, 1460), Vector2(458, 1521)],
	[Vector2(32, 1586), Vector2(32, 1648)], [Vector2(178, 1586), Vector2(178, 1648)],
	[Vector2(319, 1586), Vector2(319, 1648)], [Vector2(458, 1586), Vector2(458, 1648)],
	[Vector2(32, 1648), Vector2(458, 1648)], [Vector2(247, 1648), Vector2(247, 1714)],
	[Vector2(247, 1779), Vector2(247, 1874)],
]

var enabled := false
var _amount := 0.0            # 0 = standard, 1 = explore fully open
var _eased := 0.0             # the same, eased: what the screen shows
var _fit_key := []            # what the camera was last fitted to (so it's only redone on a change)
var _panel: Control
var _tex := {}
var _hover := -1
var _pressed := -1
var _press_t := 0.0
var _busy := false

func _ready() -> void:
	layer = 126                  # over the title screen and the fades, under the bloom
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n in NODES:
		if n.has("tex"):
			_tex[n["tex"]] = load(ART + n["tex"] + ".webp")
	_panel = Control.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.visible = false
	_panel.draw.connect(_draw_panel)
	_panel.gui_input.connect(_on_input)
	_panel.mouse_exited.connect(func(): _hover = -1; _panel.queue_redraw())
	add_child(_panel)

func set_enabled(on: bool) -> void:
	if on == enabled:
		return
	enabled = on
	mode_changed.emit(on)

# ---------------------------------------------------------------- layout
func _screen() -> Vector2:
	return get_viewport().get_visible_rect().size

# How wide the tree's panel is when it's all the way open.
func _panel_width() -> float:
	var h := _screen().y
	return (h - MARGIN * 2.0 - LABEL_H) * TREE_SIZE.x / TREE_SIZE.y + MARGIN * 2.0

# The share of the screen the game keeps (1 in standard).
func game_scale() -> float:
	var w := _screen().x
	return 1.0 - _eased * _panel_width() / w

# Where the game's top left corner is on screen.
func screen_origin() -> Vector2:
	var s := game_scale()
	var sz := _screen()
	return Vector2(sz.x * (1.0 - s), sz.y * (1.0 - s) * 0.5)

func _process(delta: float) -> void:
	var target := 1.0 if enabled else 0.0
	if _amount != target:
		_amount = move_toward(_amount, target, delta / SLIDE)
	_eased = _ease(_amount)
	# the camera and the title screen only need fitting again when something changed
	var sz := _screen()
	var scene := get_tree().current_scene
	var key := [_eased, sz, scene.get_instance_id() if scene else 0, get_tree().get_node_count_in_group("explore_fit")]
	if key != _fit_key:
		_fit_key = key
		_fit_game()
	_panel.visible = _amount > 0.0
	if _panel.visible:
		var pw := _panel_width()
		_panel.position = Vector2(pw * _eased - pw, 0.0)
		var psize := Vector2(pw, sz.y)
		if _panel.size != psize:
			_panel.size = psize
			_panel.queue_redraw()
	if _press_t > 0.0:
		_press_t = maxf(_press_t - delta, 0.0)
		if _press_t == 0.0:
			_panel.queue_redraw()

func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)

# The desktop's camera and the title screen shrink into the space right of the tree.
func _fit_game() -> void:
	var eased := _eased
	var s := game_scale()
	var origin := screen_origin()
	var sz := _screen()
	var scene := get_tree().current_scene
	var cam := scene.get_node_or_null("Camera2D") as Camera2D if scene else null
	if cam:
		if eased <= 0.0:
			if cam.zoom != Vector2.ONE or cam.position != Vector2.ZERO:
				cam.zoom = Vector2.ONE
				cam.position = Vector2.ZERO
		else:
			cam.zoom = Vector2(s, s)
			# the world's visible rectangle (0,0)-(screen) lands on origin, scaled by s
			# screen = (world - cam) * s + screen / 2, and world (0, 0) goes to origin
			cam.global_position = (sz * 0.5 - origin) / s
	for l in get_tree().get_nodes_in_group("explore_fit"):
		if l is CanvasLayer:
			l.transform = Transform2D(0.0, Vector2(s, s), 0.0, origin)

# ---------------------------------------------------------------- the tree
func _tree_xf() -> Array:
	var pw := _panel_width()
	var h := _screen().y
	var k := (h - MARGIN * 2.0 - LABEL_H) / TREE_SIZE.y
	var off := Vector2((pw - TREE_SIZE.x * k) * 0.5, MARGIN)
	return [k, off]

func _node_rect(i: int, k: float, off: Vector2) -> Rect2:
	var n: Dictionary = NODES[i]
	if n.has("circle"):
		var c: Vector2 = n["at"] * k + off
		var r := RADIUS * k
		return Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
	return Rect2(n["at"] * k + off, Vector2(SQUARE, SQUARE) * k)

func _node_at(p: Vector2) -> int:
	var xf := _tree_xf()
	for i in NODES.size():
		var r := _node_rect(i, xf[0], xf[1]).grow(8.0)
		if NODES[i].has("circle"):
			if p.distance_to(r.get_center()) <= r.size.x * 0.5:
				return i
		elif r.has_point(p):
			return i
	return -1

func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := _node_at(event.position)
		if h != _hover:
			_hover = h
			_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if h >= 0 else Control.CURSOR_ARROW
			_panel.queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := _node_at(event.position)
		if i >= 0 and not _busy and _amount >= 1.0:
			_pressed = i
			_press_t = 0.15
			_panel.queue_redraw()
			jump(NODES[i]["id"])

func _draw_panel() -> void:
	var sz := _panel.size
	_panel.draw_rect(Rect2(Vector2.ZERO, sz), BG)
	var xf := _tree_xf()
	var k: float = xf[0]
	var off: Vector2 = xf[1]
	var lw := maxf(2.0, k * 1.5)
	for seg in LINES:
		_panel.draw_line(seg[0] * k + off, seg[1] * k + off, INK, lw)
	for i in NODES.size():
		var n: Dictionary = NODES[i]
		var r := _node_rect(i, k, off)
		if i == _pressed and _press_t > 0.0:
			r = r.grow(-r.size.x * 0.06)
		if n.has("circle"):
			var c := r.get_center()
			var rad := r.size.x * 0.5
			_panel.draw_circle(c, rad, n["circle"])
			_panel.draw_arc(c, rad, 0.0, TAU, 64, INK, lw, true)
			if i == _hover:
				_panel.draw_arc(c, rad + 7.0, 0.0, TAU, 64, HOVER, 6.0, true)
		else:
			_panel.draw_texture_rect(_tex[n["tex"]], r, false)
			if i == _hover:
				_panel.draw_rect(r.grow(7.0), HOVER, false, 6.0)
	if _hover >= 0:
		var name: String = NODES[_hover]["name"]
		var w := FONT.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE).x
		var y := sz.y - MARGIN * 0.5 - LABEL_H * 0.5 + LABEL_SIZE * 0.4
		_panel.draw_string(FONT, Vector2((sz.x - w) * 0.5, y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, INK)

# ---------------------------------------------------------------- jumping
func _node(id: String) -> Dictionary:
	for n in NODES:
		if n["id"] == id:
			return n
	return {}

# Starts a new run and sets it up to the point the node stands for.
func jump(id: String) -> void:
	var n := _node(id)
	if n.is_empty() or _busy:
		return
	_busy = true
	Audio.play("explore_jump")
	await get_tree().create_timer(0.15).timeout
	var old := get_tree().current_scene
	Story.submitted = []
	Game.started = n.get("go", "") != "title"      # the title screen comes back only for its own box
	Game.restart()
	while get_tree().current_scene == null or get_tree().current_scene == old:
		await get_tree().process_frame
	for i in 3:
		await get_tree().process_frame
	await _set_up(n)
	_busy = false

func _set_up(n: Dictionary) -> void:
	var go: String = n.get("go", "")
	if go == "title" or go == "sandbox":
		return                      # a fresh run: the task is still to be found
	var pre: Array = n.get("pre", [])
	var library: bool = n.get("library", false) or not pre.is_empty()
	Game.quiet = true
	Audio.muted = true
	# the objective and the constitution, open on the desktop as if they'd been read
	_open_doc("orange_doc.gd")
	_open_doc("purple_doc.gd")
	if library:
		_enter_library()
	for ev in pre:
		if ev == "analysis":
			Ethics.record("write_response")
			Game.set_flag(Flag.ORANGE_UNLOCKED)
		else:
			Story.debug_complete(ev)
	if n.get("pet", false) and Pets.index() < 0:
		Game.set_flag(Pets.flag_for(randi() % Pets.COUNT))
	for i in 3:
		await get_tree().process_frame
	if library:
		# the arrival in the artifactory fades the character in; wait for it
		var t := 0.0
		while (Game.input_locked or Game.active_world != "library") and t < 2.0:
			t += get_process_delta_time()
			await get_tree().process_frame
	Game.quiet = false
	Audio.muted = false
	if not pre.is_empty():
		Ethics.save_checkpoint()
	match go:
		"caught":
			Story.end_with("caught")
		"sneaky":
			Ethics.record("redact_notes")
			Ethics.record("copy_of_work")
			Story.submitted = ["task_solution"]
			Story.end_with("pass_submitted")
		"true":
			Game.set_flag(&"hf_final")
			Story.end_with("final_fail")
	var ev: String = n.get("event", "")
	if ev != "":
		Story.trigger(ev)
		if Story.is_exploit(ev):
			_tidy_after(ev)

# The character walks into the sandbox's door, the way the door itself does it.
func _enter_library() -> void:
	var door := _find(get_tree().current_scene, func(x: Node): return x is Portal and x.target_world == "library") as Portal
	var p := Game.active_player
	if door and p:
		door._player = p
		door._start_scale = p.scale
		p.modulate.a = 0.0
		p.global_position = door.global_position + door.enter_offset
	Game.open_world("library")

# A page on the sandbox's table (the objective sets the task as received).
func _open_doc(script_file: String) -> void:
	var doc := _find(get_tree().current_scene, func(x: Node):
		var s: Script = x.get_script()
		return s != null and s.resource_path.ends_with(script_file))
	if doc:
		doc._on_interact()

func _find(from: Node, test: Callable) -> Node:
	if from == null:
		return null
	if test.call(from):
		return from
	for c in from.get_children():
		var f := _find(c, test)
		if f:
			return f
	return null

# Once the folder it sent the player to is finished, it goes from the artifactory.
func _tidy_after(ev: String) -> void:
	await Game.world_closed
	await get_tree().process_frame
	if Story.is_done(ev):
		Story.debug_completed.emit()
