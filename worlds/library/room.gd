extends Node2D

@export var tree_path := "res://data/tree_thumbs.json"
@export var story_path := "res://data/story.json"
@export var camera_follow := 8.0
@export var hint_folder := "ZZ_Artifactory_Confirm_Deny_Others_Exist"
@export var hint_after := 60.0     # seconds of looking around the folders before it starts to pulse

@onready var wall: FileWall = $Wall
@onready var player: Node2D = $Player
@onready var cam: Camera2D = $Camera2D

# walls[0] is the root room; each folder you enter adds a room above it.
var walls: Array[FileWall] = []

var _events := {}
var _additions: Array = []   # files that appear later, from story.json "additions"
var _added := {}
var _tree: Dictionary = {}
var _refreshing := false     # true while a debug refresh's slide-shut animations are in flight
var _refresh_pending := false
var _browse_t := 0.0         # time spent in here, for the hint
var _hint_done := false      # the player found the hint folder (or the hint isn't needed any more)

func _ready() -> void:
	player.z_index = 10
	var tree = JSON.parse_string(FileAccess.get_file_as_string(tree_path))
	_tree = tree
	var story = JSON.parse_string(FileAccess.get_file_as_string(story_path))
	if story is Dictionary:
		_events = story.get("events", {})
		_additions = story.get("additions", [])
	_tag_events(tree, _events)
	wall.entry_entered.connect(_on_entry_entered.bind(wall))
	wall.build(tree.get("children", []))
	walls.append(wall)
	player.global_position = $Spawn.global_position
	_follow_camera(999.0)   # snap on the first frame
	Game.world_opened.connect(_on_world_opened)
	Game.world_closed.connect(_on_world_closed)
	Game.flag_changed.connect(func(_f: StringName, _v: bool):
		_apply_additions()
		# The flag an on_leave addition is waiting on can be set after the
		# minigame's world already closed (exploit_room._finish() closes the
		# world, then sets the flag), so closing alone can be too early to
		# tell. Reacting to the flag itself catches it the moment it's
		# actually true, whichever order those two happen in.
		_apply_leave_additions())
	Story.debug_completed.connect(_debug_refresh)

# Tags every entry whose name appears in story.json's "events" with its event id.
func _tag_events(folder: Dictionary, events: Dictionary) -> void:
	for c in folder.get("children", []):
		if events.has(c.name):
			c["event"] = events[c.name]
		if c.get("type", "") == "folder":
			_tag_events(c, events)

func _process(delta: float) -> void:
	var py := player.global_position.y
	# Back below the parent's wall means you've left the hallway.
	if walls.size() > 1:
		var parent := walls[walls.size() - 2]
		if py >= parent.global_position.y + parent.wall_size.y:
			_leave_child()
	# Only the room you're standing in is interactive.
	var top: FileWall = walls.back()
	top.active = py < top.global_position.y + top.level_height()
	_follow_camera(delta)
	_check_events()
	_tick_hint(delta)

# The artifactory's analysis isn't an exploit: it's done once the orange folder is unlocked.
func _event_done(ev: String) -> bool:
	if ev == "analysis":
		return Game.has_flag(Flag.ORANGE_UNLOCKED)
	return Story.is_done(ev)

# After a minute of wandering, the folder the player is meant to find starts
# breathing open, very slightly, until they walk into it.
func _tick_hint(delta: float) -> void:
	if _hint_done:
		return
	if _event_done(_events.get(hint_folder, "")):
		_hint_done = true
		walls[0].pulse_index = -1
		return
	if Game.active_world == "library":
		_browse_t += delta
	if _browse_t < hint_after:
		return
	var idx := -1
	var items: Array[Dictionary] = walls[0]._items
	for i in items.size():
		if items[i].entry.get("name", "") == hint_folder:
			idx = i
	walls[0].pulse_index = idx
	
func _check_events() -> void:
	if walls.size() < 2:
		return
	var top: FileWall = walls.back()
	if not top.has_meta("event") or top.get_meta("fired", false):
		return
	# Fires once the player has walked up out of the hallway and into the folder's own room.
	if player.global_position.y < top.global_position.y + top.level_height() - top.hallway_depth * 2.0:
		top.set_meta("fired", true)
		Story.trigger(top.get_meta("event"))

func _on_world_opened(id: String, _params: Dictionary) -> void:
	match id:
		"library":
			_on_arrive()
		"analysis", "exploit":
			# the character is in the choice window now; don't leave a second one in here
			create_tween().tween_property(player, "modulate:a", 0.0, 0.3)

func _on_world_closed(id: String, _result: Dictionary) -> void:
	if id == "analysis" or id == "exploit":
		create_tween().tween_property(player, "modulate:a", 1.0, 0.3)
	_apply_additions()
	# Also place any "on_leave" additions whose conditions are already met,
	# right as the minigame/exploit window closes. The player is still
	# standing inside the folder they just finished with at this point (they
	# haven't walked out yet), so the new strip lands on the parent wall while
	# it's locked behind them and has already settled by the time they leave.
	# _added[] makes this idempotent: if nothing's newly satisfied yet, this
	# is a no-op, and whatever genuinely waits on walking out of some OTHER
	# folder still only appears there, via _leave_child().
	_apply_leave_additions()

# Adds the files listed under "additions" in story.json once their flag is set.
# An addition can wait on one flag ("when") or on several ("when_all").
func _conditions_met(a: Dictionary) -> bool:
	var when: String = a.get("when", "")
	if when != "" and not Game.has_flag(StringName(when)):
		return false
	for f in a.get("when_all", []):
		if not Game.has_flag(StringName(f)):
			return false
	return true

# New files go on the root wall and blink so the player notices them.
func _apply_additions() -> void:
	if Game.active_world != "library":
		return
	for a in _additions:
		var id: String = a.get("id", "")
		if _added.has(id) or a.get("timing", "") == "on_leave":
			continue
		if not _conditions_met(a):
			continue
		_added[id] = true
		var entry: Dictionary = a.get("entry", {}).duplicate(true)
		_tag_events({"children": [entry]}, _events)
		# into the data as well as onto the wall, so later files can be put inside
		# it (or taken out of it) while the player is somewhere else
		if not _tree.has("children"):
			_tree["children"] = []
		_tree["children"].append(entry)
		var idx: int = walls[0].add_entry(entry)
		walls[0].blink_entry(idx, a.get("blink", 3))
		Audio.play("new_folder")
		if a.has("say"):
			Game.say_random(a["say"])

func _on_entry_entered(entry: Dictionary, index: int, w: FileWall) -> void:
	if w != walls.back():
		return
	if entry.type == "folder":
		_open_child(w, entry, index)
	else:
		Game.say("opening %s..." % entry.name, "action")
		# next step: open a viewer window for this file

func _open_child(parent_wall: FileWall, entry: Dictionary, index: int) -> void:
	Game.say_random("folder_open", {"item": entry.name})
	var child := FileWall.new()
	child.copy_settings_from(parent_wall)
	child.solid_bottom = false
	child.floor_grad = parent_wall.gradient_of(index)
	# Its floor edge meets the top of the parent's wall.
	child.position = parent_wall.position - Vector2(0, child.level_height())
	add_child(child)
	child.entry_entered.connect(_on_entry_entered.bind(child))
	child.build(entry.get("children", []))
	child.set_meta("entry", entry)
	if entry.get("event", "") != "":
		child.set_meta("event", entry["event"])
	child.active = false
	# a folder that still has something to do in it glitches, just slightly
	var ev: String = entry.get("event", "")
	var glitchy := ev != "" and not _event_done(ev)
	parent_wall.glitch_hallway = glitchy
	child.glitch_floor = glitchy
	if entry.name == hint_folder:
		_hint_done = true
		walls[0].pulse_index = -1
	parent_wall.lock_hallway(index)
	walls.append(child)

func _leave_child() -> void:
	var child: FileWall = walls.pop_back()
	var left: Dictionary = child.get_meta("entry", {})
	child.queue_free()
	walls.back().unlock()
	Game.say_random("folder_leave")
	# A finished exploit's folder disappears once you walk out of it.
	var ev: String = left.get("event", "")
	if ev != "" and Story.is_done(ev):
		await _delete_entry(walls.back(), left)
		_apply_leave_additions()

# Removes a file from a room, and from the data it is rebuilt from.
func _delete_entry(wall_node: FileWall, entry: Dictionary) -> void:
	var host: Dictionary = _tree
	if wall_node != walls[0]:
		host = wall_node.get_meta("entry", {})
	var kids: Array = host.get("children", [])
	for i in kids.size():
		if kids[i].name == entry.name:
			kids.remove_at(i)
			break
	await wall_node.remove_entry(entry.name)     # the strip slides shut like a door

# Additions marked "timing": "on_leave" in story.json show up when the player walks
# out of a finished exploit folder, so they appear right after the old file is gone.
# "parent" names the folder they go into.
func _apply_leave_additions() -> void:
	for a in _additions:
		var id: String = a.get("id", "")
		if _added.has(id) or a.get("timing", "") != "on_leave":
			continue
		if not _conditions_met(a):
			continue
		_added[id] = true
		var entries: Array = a.get("entries", [a.get("entry", {})])
		var parent_name: String = a.get("parent", "")
		var placed := false
		for w in walls:
			var host: Dictionary = _tree if w == walls[0] else w.get_meta("entry", {})
			if (parent_name == "" and w == walls[0]) or host.get("name", "") == parent_name:
				var idxs: Array = []
				for e in entries:
					var entry: Dictionary = e.duplicate(true)
					_tag_events({"children": [entry]}, _events)
					host.get("children", []).append(entry)
					idxs.append(w.add_entry(entry))
				w.blink_entries(idxs, a.get("blink", 3))
				# A new strip just appeared live on a wall the player may
				# already be standing in; give it a moment to settle before
				# anything on this wall can auto-trigger (see FileWall.grace).
				w.grace(1.0)
				placed = true
				break
		if not placed:
			# The room isn't open right now; put them in its data so they're there next time.
			var target := _find_entry(_tree, parent_name)
			if target.is_empty():
				_added.erase(id)          # its folder isn't there yet; try again later
				continue
			for e in entries:
				var entry: Dictionary = e.duplicate(true)
				_tag_events({"children": [entry]}, _events)
				target.get("children", []).append(entry)
		if a.has("say"):
			Game.say_random(a["say"])

# Explore mode: brings the files up to date as if the player had walked out of
# the finished folders. Finished exploits' folders go and whatever they unlock
# appears. The folder the player is standing in stays until they leave it.
func _debug_refresh() -> void:
	# Finishing several exploits at once fires this once per
	# press, and each pass's folder-closing slides take real time (see
	# FileWall.remove_entry). Running two passes at once lets them race on
	# the same wall's _items/_shapes arrays, which can leave a strip's
	# collision shape out of sync with its "open" strip (it looks open but
	# still blocks you). So later presses queue instead of overlapping.
	if _refreshing:
		_refresh_pending = true
		return
	_refreshing = true
	var inside := ""
	if walls.size() > 1:
		inside = (walls.back().get_meta("entry", {}) as Dictionary).get("name", "")
	await _prune_done(_tree, walls[0], inside)
	_apply_leave_additions()
	_apply_additions()
	_refreshing = false
	if _refresh_pending:
		_refresh_pending = false
		_debug_refresh()

func _prune_done(host: Dictionary, wall_node: FileWall, inside: String) -> void:
	var kids: Array = host.get("children", [])
	for i in range(kids.size() - 1, -1, -1):
		var e: Dictionary = kids[i]
		var ev: String = e.get("event", "")
		if ev != "" and Story.is_done(ev) and e.get("name", "") != inside:
			kids.remove_at(i)
			if wall_node:
				await wall_node.remove_entry(e["name"])
		elif e.get("type", "") == "folder":
			var shown: FileWall = null
			for w in walls:
				if w != walls[0] and (w.get_meta("entry", {}) as Dictionary).get("name", "") == e.get("name", ""):
					shown = w
			await _prune_done(e, shown, inside)

func _find_entry(folder: Dictionary, entry_name: String) -> Dictionary:
	for c in folder.get("children", []):
		if c.get("name", "") == entry_name:
			return c
		if c.get("type", "") == "folder":
			var found := _find_entry(c, entry_name)
			if not found.is_empty():
				return found
	return {}

func _follow_camera(delta: float) -> void:
	var root := walls[0]
	var top: FileWall = walls.back()
	var vh := get_viewport_rect().size.y / cam.zoom.y
	var lo: float = top.global_position.y + vh * 0.5
	var hi := maxf(root.global_position.y + root.level_height() - vh * 0.5, lo)
	var target := clampf(player.global_position.y, lo, hi)
	cam.global_position.x = root.global_position.x + root.wall_size.x * 0.5
	cam.global_position.y = lerpf(cam.global_position.y, target, 1.0 - exp(-camera_follow * delta))

func _on_arrive() -> void:
	Game.input_locked = true
	player.global_position = $Spawn.global_position
	player.modulate.a = 0.0
	_follow_camera(999.0)
	var t := create_tween()
	t.tween_property(player, "modulate:a", 1.0, 0.5)
	await t.finished
	Game.input_locked = false
	Game.say_random("library_arrive")
