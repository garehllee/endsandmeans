extends CanvasLayer
# The landing screen on boot: the whole screen grey with the logo, and
# sandbox.exe drifting around like a DVD logo, turning slowly as it goes.
# Clicking it fades the landing away and starts the game (the notepad's
# first lines, moving with the arrows). Main only adds it once per launch;
# restarting a run doesn't bring it back.

const BG := Color("e7e7e7")
const LOGO := preload("res://art/landing/logo.webp")
const ICON := preload("res://art/landing/sandbox_icon.webp")
const LOGO_HEIGHT := 0.86      # of the screen's height
const ICON_SIZE := 560.0       # drawn width of the icon picture, pixels
const DISC := 128.0 / 317.0    # the disc's radius as a share of the picture (the rest is glow)
const SPEED := 230.0           # pixels a second
const SPIN := 0.25             # radians a second
const FADE := 0.7

# Standard or Explore, bottom left. Explore opens the game's tree beside the game.
const RADIO_ON := preload("res://art/explore/radio_on.webp")
const RADIO_OFF := preload("res://art/explore/radio_off.webp")
const LABELS := [preload("res://art/explore/label_standard.webp"), preload("res://art/explore/label_explore.webp")]
const MODE_SCALE := 1.3
const MODE_MARGIN := Vector2(110.0, 110.0)
const MODE_GAP := 150.0        # between the two rows
const HOVER := Color("002aff")
var _mode_hover := -1

var _canvas: Control
var _pos := Vector2.ZERO
var _vel := Vector2.ZERO
var _rot := 0.0
var _hover := 0.0
var _leaving := false

func _ready() -> void:
	layer = 110
	add_to_group("explore_fit")     # Explore mode shrinks it with the rest of the game
	Game.input_locked = true
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing under the landing can be clicked
	_canvas.draw.connect(_draw_landing)
	_canvas.gui_input.connect(_on_input)
	add_child(_canvas)
	var size := _screen()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_pos = size * Vector2(rng.randf_range(0.25, 0.75), rng.randf_range(0.25, 0.75))
	_vel = Vector2(1.0 if rng.randf() < 0.5 else -1.0, 1.0 if rng.randf() < 0.5 else -1.0).normalized() * SPEED
	_rot = rng.randf_range(0.0, TAU)

func _screen() -> Vector2:
	return _canvas.get_viewport_rect().size

func _radius() -> float:
	return ICON_SIZE * DISC

func _process(delta: float) -> void:
	var size := _screen()
	var r := _radius()
	if not _leaving:
		_pos += _vel * delta
		# bounce off the edges of the screen, the disc's edge touching them
		if _pos.x < r or _pos.x > size.x - r:
			_vel.x = absf(_vel.x) * (1.0 if _pos.x < r else -1.0)
		if _pos.y < r or _pos.y > size.y - r:
			_vel.y = absf(_vel.y) * (1.0 if _pos.y < r else -1.0)
		_pos = _pos.clamp(Vector2(r, r), size - Vector2(r, r))
		_rot += SPIN * delta
	var mouse := _canvas.get_local_mouse_position()
	_mode_hover = -1 if _leaving else _mode_at(mouse)
	var over := _mode_hover < 0 and _over(mouse)
	_hover = move_toward(_hover, 1.0 if over and not _leaving else 0.0, delta / 0.12)
	_canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if over or _mode_hover >= 0 else Control.CURSOR_ARROW
	_canvas.queue_redraw()

func _over(p: Vector2) -> bool:
	return p.distance_to(_pos) <= _radius()

func _on_input(event: InputEvent) -> void:
	if _leaving:
		return
	var pressed := false
	var at := Vector2.ZERO
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		pressed = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
		at = mb.position
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		pressed = st.pressed
		at = st.position
	if not pressed:
		return
	var row := _mode_at(at)
	if row >= 0:
		Audio.play("explore_mode")
		Explore.set_enabled(row == 1)
	elif _over(at):
		_leave()

# Row 0 is Standard, row 1 Explore: the radio button and its word.
func _mode_rect(row: int) -> Rect2:
	var size := _screen()
	var h := RADIO_ON.get_height() * MODE_SCALE
	var y := size.y - MODE_MARGIN.y - h - MODE_GAP * (1 - row)
	var w := (RADIO_ON.get_width() + 20.0) * MODE_SCALE + (LABELS[row] as Texture2D).get_width() * MODE_SCALE
	return Rect2(MODE_MARGIN.x, y, w, h)

func _mode_at(p: Vector2) -> int:
	for row in 2:
		if _mode_rect(row).grow(12.0).has_point(p):
			return row
	return -1

func _draw_modes() -> void:
	var picked := 1 if Explore.enabled else 0
	for row in 2:
		var r := _mode_rect(row)
		var rs := RADIO_ON.get_size() * MODE_SCALE
		var radio := Rect2(r.position, rs)
		_canvas.draw_texture_rect(RADIO_ON if row == picked else RADIO_OFF, radio, false)
		var lt: Texture2D = LABELS[row]
		var ls := lt.get_size() * MODE_SCALE
		_canvas.draw_texture_rect(lt, Rect2(Vector2(radio.end.x + 20.0 * MODE_SCALE, r.get_center().y - ls.y * 0.5), ls), false)
		if row == _mode_hover:
			_canvas.draw_rect(r.grow(14.0), HOVER, false, 5.0)

func _leave() -> void:
	_leaving = true
	Audio.play("click_start")
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(_canvas, "modulate:a", 0.0, FADE).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		Game.input_locked = false
		Game.start_game()
		queue_free())

func _draw_landing() -> void:
	var size := _screen()
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), BG)
	var lh := size.y * LOGO_HEIGHT
	var lw := lh * LOGO.get_width() / float(LOGO.get_height())
	_canvas.draw_texture_rect(LOGO, Rect2((size - Vector2(lw, lh)) * 0.5, Vector2(lw, lh)), false)
	var s := ICON_SIZE * (1.0 + 0.06 * _hover)
	var h := s * ICON.get_height() / float(ICON.get_width())
	_canvas.draw_set_transform(_pos, _rot, Vector2.ONE)
	_canvas.draw_texture_rect(ICON, Rect2(-s * 0.5, -h * 0.5, s, h), false)
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_modes()
