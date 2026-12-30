extends Control
## F12 > Health: the two enemy-health curves (scripts/run/hp_curve.gd) as a line graph with one draggable
## point per minute. Blue is every enemy's health multiplier; orange is the extra multiplier on top for
## modified enemies (elites, champions, bosses). Drag a point up or down; letting go saves the curves.

const HpCurve = preload("res://scripts/run/hp_curve.gd")
const NORMAL_COLOR := Color("6fb4ff")
const MOD_COLOR := Color("ff8a3d")
const PAD_L := 46.0
const PAD_R := 16.0
const PAD_T := 14.0
const PAD_B := 30.0
const GRAB := 16.0

signal hovered(text: String)
signal edited

var _drag_series := ""   # "normal" or "modified" while dragging
var _drag_index := -1
var _drag_ymax := 0.0   # the axis height held fixed while a point is dragged (see _y_max)
var _hover_series := ""
var _hover_index := -1


func _init() -> void:
	custom_minimum_size = Vector2(900, 215)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _y_max() -> float:
	if _drag_ymax > 0.0:  # the axis rescales to the curve, so while dragging it stays put: otherwise a point held near the top lifts the axis, which lifts the point, up to the 12x cap
		return _drag_ymax
	var hi := 0.0
	for v in HpCurve.normal + HpCurve.modified:
		hi = maxf(hi, float(v))
	return maxf(4.0, ceilf(hi + 0.5))


func _plot() -> Rect2:
	return Rect2(PAD_L, PAD_T, size.x - PAD_L - PAD_R, size.y - PAD_T - PAD_B)


func _to_px(minute: float, v: float) -> Vector2:
	var r := _plot()
	return Vector2(r.position.x + r.size.x * minute / float(HpCurve.MINUTES - 1), r.end.y - r.size.y * v / _y_max())


func _from_py(py: float) -> float:
	var r := _plot()
	return clampf((r.end.y - py) / r.size.y * _y_max(), HpCurve.MIN_VALUE, HpCurve.MAX_VALUE)


func _draw() -> void:
	HpCurve.ensure_loaded()
	var font := ThemeDB.fallback_font
	var r := _plot()
	draw_rect(r, Color(0.04, 0.05, 0.08, 0.9))
	var ymax := _y_max()
	for k in int(ymax) + 1:  # horizontal grid, one line per whole multiplier
		var y := r.end.y - r.size.y * float(k) / ymax
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.1 if k > 0 else 0.35), 1.0)
		draw_string(font, Vector2(6, y + 5), "%dx" % k, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.74, 0.82))
	for m in HpCurve.MINUTES:
		var x := _to_px(float(m), 0.0).x
		draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(1, 1, 1, 0.07), 1.0)
		var lab := "%d:00" % m
		draw_string(font, Vector2(x - 14, r.end.y + 20), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.74, 0.82))
	_draw_series(HpCurve.normal, NORMAL_COLOR, "normal")
	_draw_series(HpCurve.modified, MOD_COLOR, "modified")


func _draw_series(pts: Array, col: Color, series: String) -> void:
	var line := PackedVector2Array()
	for i in 121:
		var minute := float(HpCurve.MINUTES - 1) * float(i) / 120.0
		line.append(_to_px(minute, HpCurve.value(pts, minute * 60.0)))
	draw_polyline(line, col, 2.5, true)
	for i in pts.size():
		var p := _to_px(float(i), float(pts[i]))
		var live := series == _drag_series and i == _drag_index
		var hot := live or (series == _hover_series and i == _hover_index)
		draw_circle(p, 7.5 if hot else 5.5, Color(0, 0, 0, 0.85))
		draw_circle(p, 6.0 if hot else 4.0, col.lightened(0.35) if hot else col)


## The point (series, index) nearest a mouse position within GRAB px, or ["", -1].
func _pick(pos: Vector2) -> Array:
	var best := ["", -1]
	var best_d := GRAB
	for series in ["normal", "modified"]:
		var pts: Array = HpCurve.normal if series == "normal" else HpCurve.modified
		for i in pts.size():
			var d := _to_px(float(i), float(pts[i])).distance_to(pos)
			if d < best_d:
				best_d = d
				best = [series, i]
	return best


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var hit := _pick(event.position)
			_drag_series = hit[0]
			_drag_index = hit[1]
			if _drag_index >= 0:
				_drag_ymax = _y_max()
				_set_point(event.position.y)
		else:
			if _drag_index >= 0:
				_drag_series = ""
				_drag_index = -1
				_drag_ymax = 0.0
				HpCurve.save()
				edited.emit()
				queue_redraw()
	elif event is InputEventMouseMotion:
		if _drag_index >= 0:
			_set_point(event.position.y)
		else:
			var hit := _pick(event.position)
			if hit[0] != _hover_series or hit[1] != _hover_index:
				_hover_series = hit[0]
				_hover_index = hit[1]
				_announce(_hover_series, _hover_index)
				queue_redraw()


func _set_point(py: float) -> void:
	var pts: Array = HpCurve.normal if _drag_series == "normal" else HpCurve.modified
	pts[_drag_index] = snappedf(_from_py(py), 0.01)
	_announce(_drag_series, _drag_index)
	queue_redraw()


## Describes the minute under the cursor: both curves and what an elite's health multiplier is there.
func _announce(series: String, index: int) -> void:
	if index < 0:
		hovered.emit("")
		return
	var n: float = float(HpCurve.normal[index])
	var m: float = float(HpCurve.modified[index])
	hovered.emit("%d:00   enemies %.2fx   modified extra %.2fx   ->   elites and champions %.2fx" % [index, n, m, n * m])
