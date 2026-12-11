extends Node
class_name ViewportFit
# Renders a window's world at about the size it shows on screen, not at its
# full design size. The worlds are laid out 2000 units across, but a window
# that wide is only ~950 pixels on a 1080p screen, so drawing all 2000 and
# shrinking the picture wastes most of the work (it matters most on the web).
#
# The SubViewport keeps its world coordinates (size_2d_override) and the
# container's stretch_shrink sets how many units go into each pixel it
# actually draws. It never draws fewer pixels than the screen shows.
#
# Shaders that work in pixels read world_px_scale (pixels per unit, 1 at
# full size) so their effects stay the same size on screen.

static var px_scale := 1.0

var _box: SubViewportContainer
var _vp: SubViewport
var _shrink := 0

func setup(box: SubViewportContainer) -> void:
	_box = box
	for c in box.get_children():
		if c is SubViewport:
			_vp = c
	_box.resized.connect(_update_override)
	_update_override.call_deferred()

func _update_override() -> void:
	if _vp == null:
		return
	_vp.size_2d_override = Vector2i(_box.size.round())
	_vp.size_2d_override_stretch = true

func _process(_delta: float) -> void:
	if _vp == null or not _box.is_visible_in_tree():
		return
	# screen pixels per unit: the window's stretch times the camera (and the window's own scale)
	var scale := (_box.get_viewport().get_final_transform() * _box.get_global_transform_with_canvas()).get_scale().x
	if scale <= 0.0:
		return
	var shrink := clampi(floori(1.0 / scale + 0.001), 1, 4)
	if shrink == _shrink:
		return
	_shrink = shrink
	_update_override()
	_box.stretch_shrink = shrink
	px_scale = 1.0 / shrink
	RenderingServer.global_shader_parameter_set("world_px_scale", px_scale)
	RenderingServer.global_shader_parameter_set("world_lod_shift", log(float(shrink)) / log(2.0))
