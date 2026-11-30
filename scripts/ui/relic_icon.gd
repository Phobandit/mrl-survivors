extends Control
## A toy's icon (toys are internally "relics"): its drawn art (toy_art.gd) on a disc in its
## rarity color, scaled to fit the control. Used by summon result cards and tooltips.
## Locked toys show as a dark disc with the toy's silhouette.

const ToyArt = preload("res://scripts/ui/toy_art.gd")

var relic_id := ""
var locked := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if not GameData.RELICS.has(relic_id):
		return
	var s := minf(size.x, size.y) * 0.5  # radius of the disc
	var c := size / 2.0
	var rarity: int = GameData.RELICS[relic_id]["rarity"]
	var frame: Color = GameData.RARITY_COLORS[rarity]
	draw_circle(c, s, Color(0.06, 0.07, 0.11) if locked else frame.darkened(0.7))
	draw_arc(c, s, 0.0, TAU, 48, frame.darkened(0.5) if locked else frame, maxf(2.0, s * 0.06))
	# The toy stands inside the disc, its feet near the bottom edge
	var box := Rect2(c - Vector2(s * 0.8, s * 0.82), Vector2(s * 1.6, s * 1.55))
	ToyArt.draw_toy(self, relic_id, box, locked)
