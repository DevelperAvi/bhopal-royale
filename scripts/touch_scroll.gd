class_name TouchScroll
extends Node
# Makes a ScrollContainer work properly on a phone:
#  * a wide, clearly visible scrollbar that is easy to grab with a thumb;
#  * drag-to-scroll from anywhere in the list, even when the finger starts
#    on a card or button (Godot's own drag-scroll stops at buttons, which
#    swallow the touch), with momentum after the finger lifts;
#  * a drag never "clicks" the button it started on.
# Usage: TouchScroll.attach(scroll_container)

const DRAG_START_PX := 12.0   # finger travel before a touch becomes a scroll
const BAR_WIDTH := 22.0
const FRICTION := 5.0         # momentum decay per second

var _scroll: ScrollContainer
var _touch_id := -1
var _start := Vector2.ZERO
var _dragging := false
var _velocity := 0.0          # px/s, positive = content moves up
var _last_t := 0
var _blocked: Control = null  # button whose click is suppressed for this drag

static func attach(scroll: ScrollContainer) -> TouchScroll:
	var ts := TouchScroll.new()
	ts.name = "TouchScroll"
	ts._scroll = scroll
	scroll.add_child(ts)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = int(DRAG_START_PX)
	_style_bar(scroll.get_v_scroll_bar())
	return ts

static func _style_bar(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = BAR_WIDTH
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.08)
	track.set_corner_radius_all(int(BAR_WIDTH * 0.5))
	track.content_margin_left = 4
	track.content_margin_right = 4
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(0.85, 0.70, 0.32, 0.75)
	grab.set_corner_radius_all(int(BAR_WIDTH * 0.5))
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = Color(0.95, 0.80, 0.40, 0.9)
	var grab_pr := grab.duplicate() as StyleBoxFlat
	grab_pr.bg_color = Color(1.0, 0.86, 0.45, 1.0)
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	bar.add_theme_stylebox_override("grabber", grab)
	bar.add_theme_stylebox_override("grabber_highlight", grab_hi)
	bar.add_theme_stylebox_override("grabber_pressed", grab_pr)

func _process(delta: float) -> void:
	if _dragging or not _scroll.is_visible_in_tree():
		return
	if absf(_velocity) < 20.0:
		_velocity = 0.0
		return
	_scroll.scroll_vertical = int(_scroll.scroll_vertical + _velocity * delta)
	_velocity *= maxf(0.0, 1.0 - FRICTION * delta)

func _input(event: InputEvent) -> void:
	if _scroll == null or not _scroll.is_visible_in_tree():
		return
	# Real touches on a phone, real mouse on a PC; skip the emulated copies
	# (the project emulates each from the other) so nothing counts twice.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_press(t.index, t.position)
		elif t.index == _touch_id:
			_release()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _touch_id:
			_move(d.position, d.relative)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press(0, mb.position)
			elif _touch_id == 0:
				_release()
	elif event is InputEventMouseMotion and _touch_id == 0:
		var mm := event as InputEventMouseMotion
		_move(mm.position, mm.relative)

func _content_rect() -> Rect2:
	var r := _scroll.get_global_rect()
	var bar := _scroll.get_v_scroll_bar()
	if bar.visible:
		r.size.x -= bar.size.x # the bar itself drags normally
	return r

func _press(id: int, pos: Vector2) -> void:
	_velocity = 0.0
	if _touch_id != -1 or not _content_rect().has_point(pos):
		return
	# Sliders and text fields keep their own drags.
	var hov := _scroll.get_viewport().gui_get_hovered_control()
	if hov is Range or hov is LineEdit or hov is TextEdit:
		return
	_touch_id = id
	_start = pos
	_dragging = false
	_last_t = Time.get_ticks_msec()

func _move(pos: Vector2, rel: Vector2) -> void:
	if not _dragging:
		var d := pos - _start
		if absf(d.y) < DRAG_START_PX or absf(d.y) < absf(d.x):
			return
		_dragging = true
		_block_click()
	_scroll.scroll_vertical = int(_scroll.scroll_vertical - rel.y)
	var now := Time.get_ticks_msec()
	var dt := maxf(float(now - _last_t) / 1000.0, 0.001)
	_last_t = now
	_velocity = lerpf(_velocity, -rel.y / dt, 0.35)
	_scroll.get_viewport().set_input_as_handled()

func _release() -> void:
	_touch_id = -1
	if _dragging:
		_dragging = false
		if Time.get_ticks_msec() - _last_t > 80:
			_velocity = 0.0 # finger paused before lifting: no fling
		# Let the button see its release (so it un-presses), then re-enable.
		if _blocked and is_instance_valid(_blocked):
			_unblock.call_deferred(_blocked)
		_blocked = null

# The press already went to the card/button under the finger. Mute its
# signals for this gesture so lifting the finger doesn't select it.
func _block_click() -> void:
	var c: Node = _scroll.get_viewport().gui_get_hovered_control()
	while c and c != _scroll and not (c is BaseButton):
		c = c.get_parent()
	if c is BaseButton:
		_blocked = c
		c.set_block_signals(true)

func _unblock(c: Control) -> void:
	if is_instance_valid(c):
		c.set_block_signals(false)
