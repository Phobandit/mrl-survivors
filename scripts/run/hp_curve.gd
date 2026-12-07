extends RefCounted
## Enemy health over the run, as two editable curves with one point per minute (0:00 to 10:00,
## then held flat), smoothed between the points (monotone cubic, so it never overshoots a point).
##   normal   - the multiplier on every enemy's base HP (what World._hp_mult() uses, before the stage's own hp_mult)
##   modified - an extra multiplier for modified enemies (elites, champions, Vault Guardians, Warchiefs; not the
##              stage boss), on top of the normal one (World.mod_hp_mult())
## The F12 > Health graph edits these and saves them to data/hp_curve.json (an editor / debug run writes
## the project file, so the numbers ship with the next export; any other build writes user://).
## A saved file is read at startup; with none, the defaults below apply.

const MINUTES := 11
const FILE_RES := "res://data/hp_curve.json"
const FILE_USER := "user://hp_curve.json"
const DEFAULT_NORMAL := [0.70, 0.93, 1.16, 1.39, 1.62, 1.85, 2.08, 2.31, 2.54, 2.77, 3.00]
const DEFAULT_MODIFIED := [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]  # flat for now (2026-12-05); kept as a dial for elite difficulty
const MIN_VALUE := 0.1
const MAX_VALUE := 12.0

static var normal: Array = []
static var modified: Array = []
static var path_override := ""  # tests point this at a scratch file
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	normal = DEFAULT_NORMAL.duplicate()
	modified = DEFAULT_MODIFIED.duplicate()
	for path in ([path_override] if path_override != "" else [FILE_RES, FILE_USER]):
		_read(path)


static func _read(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return
	for key in ["normal", "modified"]:
		var arr = data.get(key)
		if typeof(arr) == TYPE_ARRAY and arr.size() == MINUTES and arr.all(func(x): return typeof(x) == TYPE_FLOAT or typeof(x) == TYPE_INT):
			var clean: Array = arr.map(func(x): return clampf(float(x), MIN_VALUE, MAX_VALUE))
			if key == "normal":
				normal = clean
			else:
				modified = clean


## Re-reads the saved file (tests).
static func reload() -> void:
	_loaded = false
	ensure_loaded()


static func save() -> bool:
	ensure_loaded()
	var path := path_override
	if path == "":
		path = FILE_RES if OS.has_feature("editor") else FILE_USER
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null and path == FILE_RES:  # a read-only project (an export): keep it in the user folder
		f = FileAccess.open(FILE_USER, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"normal": normal.map(func(x): return snappedf(x, 0.01)), "modified": modified.map(func(x): return snappedf(x, 0.01))}, "\t"))
	return true


static func reset_normal() -> void:
	ensure_loaded()
	normal = DEFAULT_NORMAL.duplicate()


static func reset_modified() -> void:
	ensure_loaded()
	modified = DEFAULT_MODIFIED.duplicate()


static func normal_at(t: float) -> float:
	ensure_loaded()
	return value(normal, t)


static func modified_at(t: float) -> float:
	ensure_loaded()
	return value(modified, t)


## The curve through `pts` (one point per minute) at run time t seconds: monotone cubic Hermite
## (Fritsch-Carlson), held flat before 0:00 and after the last point.
static func value(pts: Array, t: float) -> float:
	var n := pts.size()
	if n == 0:
		return 1.0
	var x := clampf(t / 60.0, 0.0, float(n - 1))
	var i := mini(int(x), n - 2)
	if n < 2:
		return float(pts[0])
	var f := x - float(i)
	var m0 := _slope(pts, i)
	var m1 := _slope(pts, i + 1)
	var y0 := float(pts[i])
	var y1 := float(pts[i + 1])
	var f2 := f * f
	var f3 := f2 * f
	return (2.0 * f3 - 3.0 * f2 + 1.0) * y0 + (f3 - 2.0 * f2 + f) * m0 + (-2.0 * f3 + 3.0 * f2) * y1 + (f3 - f2) * m1


## Tangent at point i (per minute): the average of the neighbouring slopes, zero at a peak or a dip
## (so the curve stays between its points), and the end slopes at the ends.
static func _slope(pts: Array, i: int) -> float:
	var n := pts.size()
	if i == 0:
		return float(pts[1]) - float(pts[0])
	if i == n - 1:
		return float(pts[n - 1]) - float(pts[n - 2])
	var a := float(pts[i]) - float(pts[i - 1])
	var b := float(pts[i + 1]) - float(pts[i])
	if a * b <= 0.0:
		return 0.0
	return 2.0 * a * b / (a + b)  # harmonic mean: never steeper than either neighbour allows
