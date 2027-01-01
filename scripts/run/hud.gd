extends CanvasLayer
## In-run HUD plus the modal level-up, pause and results panels.
## Runs while the tree is paused so the modals stay interactive.

const UI = preload("res://scripts/ui/ui.gd")
const Indicators = preload("res://scripts/run/offscreen_indicators.gd")
const Minimap = preload("res://scripts/run/minimap.gd")
const DodgeMeter = preload("res://scripts/run/dodge_meter.gd")
const PaydayMeter = preload("res://scripts/run/payday_meter.gd")
const WeaponIcon = preload("res://scripts/ui/weapon_icon.gd")
const CharacterSheet = preload("res://scripts/ui/character_sheet.gd")
const WeaponSlot = preload("res://scripts/ui/weapon_slot.gd")
const TraitIcon = preload("res://scripts/ui/trait_icon.gd")
const BuffIcon = preload("res://scripts/ui/buff_icon.gd")
const BUFF_ICON_SIZE := 40.0
const HealthGlobe = preload("res://scripts/ui/health_globe.gd")
const HpBar = preload("res://scripts/ui/hp_bar.gd")
const SegmentGaps = preload("res://scripts/ui/segment_gaps.gd")
const EVENT_PANEL_W := 250.0

static var skin_owner = null  # the HUD that set UI.skin
var world
var root: Control
var xp_bar: ProgressBar
var level_label: Label
var version_label: Label   # top right: "v0.1.6"
var map_label: Label       # ...and the map's name under it
const XP_BAR_H := 14.0     # the XP bar along the bottom edge
const INFO_H := 44.0       # the version and map name's height (top right)
var time_label: Label
var kills_label: Label
var crystal_label: Label
var buff_label: Label    # banner tokens found this run
var buff_row: HBoxContainer  # active shrine buffs: one BuffIcon each (top right)
var buff_key := ""
var buff_tip_secs := -1
var weapon_row: HBoxContainer  # held weapon icons (bottom-right)
var weapon_key := ""
const WEAPON_ICON_SIZE := 52.0
var trait_box: VBoxContainer   # generic trait icons, grouped by rarity (left edge)
var trait_list: VBoxContainer  # the groups inside trait_box; hidden while collapsed
var trait_toggle: Button       # the collapse / open arrow above the trait icons
var traits_collapsed := false
var trait_key := ""            # what trait_box currently shows; rebuilt when it changes
var tooltip: PanelContainer    # details of the hovered trait / weapon icon
var tooltip_icon: Control      # the icon it describes
const TOOLTIP_W := 320.0
const TRAIT_ICON_SIZE := 44.0
const TRAIT_COLUMNS := 4
var banner: Label
var banner_time := 0.0
var vault_alert: PanelContainer  # the Vault Guardian's spawn popup (built on first use)
var vault_alert_time := 0.0
var boss_box: VBoxContainer
var boss_bar: ProgressBar
var boss_name: Label
var event_box: VBoxContainer   # tracker for the running event (top center)
var event_title: Label
var event_bar: ProgressBar
var event_info: Label
var event_fill: StyleBoxFlat
var event_panel: PanelContainer  # the nearby event's name and task (right edge)
var event_panel_site = null      # the event it describes
var health_globe: Control        # bottom-left
var health_label: Label
var shield_label: Label
var modal: Control
var mode := ""  # "", "level", "reward", "chest", "pause", "end"
var minimap = null  # the Tab map (minimap.gd) in modes with "minimap", else null
var minimap_corner = null  # ...and the small corner map shown while it's closed
var option_actions: Array = []
var trait_back: Callable


func setup(w) -> void:
	world = w
	UI.skin = "c" if bool(w.mode.get("ui_c", false)) else ""  # the terminal-look spike (Test Lab): cleared again in _exit_tree
	skin_owner = self
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# XP bar along the bottom edge with the level on it (feedback 2026-12-01: moved from the top)
	xp_bar = ProgressBar.new()
	xp_bar.show_percentage = false
	xp_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	xp_bar.offset_top = -XP_BAR_H
	var xp_bg := UI.style(Color(0.04, 0.05, 0.09, 0.9), Color(0.55, 0.7, 1.0, 0.55), 0, 0, 0.0)
	xp_bg.border_width_top = 1  # a thin rim so the bar reads against dark ground
	xp_bar.add_theme_stylebox_override("background", xp_bg)
	xp_bar.add_theme_stylebox_override("fill", UI.style(Color("4fa8ff"), Color(0, 0, 0, 0), 0, 0, 0.0))
	xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if UI.c():
		xp_bar.add_theme_stylebox_override("fill", UI.style(UI.C_CYAN, Color(0, 0, 0, 0), 0, 0, 0.0))
		xp_bar.add_child(SegmentGaps.new())
		xp_bar.get_child(0).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(xp_bar)

	level_label = UI.label("", 20, UI.GOLD, HORIZONTAL_ALIGNMENT_LEFT, 5)  # just above the bar, right of the health globe
	level_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	level_label.offset_left = 136
	level_label.offset_right = 260
	level_label.offset_top = -XP_BAR_H - 30.0
	level_label.offset_bottom = -XP_BAR_H - 2.0
	level_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	root.add_child(level_label)

	# Top right: the build's version and the map's name (above the corner minimap in Test Lab)
	var info := UI.vbox(0)
	info.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	info.offset_left = -260
	info.offset_right = -14
	info.offset_top = 6
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(info)
	version_label = UI.label(GameData.version_text(), 12, Color(0.75, 0.78, 0.9, 0.85), HORIZONTAL_ALIGNMENT_RIGHT, 4)
	version_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	info.add_child(version_label)
	map_label = UI.label(String(world.stage.get("name", "")), 16, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 5)
	info.add_child(map_label)

	time_label = UI.label("", 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 6)
	time_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	time_label.offset_left = -120
	time_label.offset_right = 120
	time_label.offset_top = 18
	time_label.offset_bottom = 60
	root.add_child(time_label)
	if UI.c():  # a big pixel timer with a cyan edge; what hangs under it moves down
		time_label.add_theme_font_size_override("font_size", 72)
		time_label.add_theme_constant_override("outline_size", 0)
		time_label.add_theme_color_override("font_shadow_color", UI.C_CYAN)
		time_label.add_theme_constant_override("shadow_offset_x", -3)
		time_label.add_theme_constant_override("shadow_offset_y", 0)
		time_label.offset_bottom = 90

	var right := UI.vbox(2)
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -260
	right.offset_right = -14
	right.offset_top = INFO_H + 6.0  # under the version and map name
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right)
	kills_label = UI.label("", 18, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 5)
	crystal_label = UI.label("", 18, Color("ff8ee6"), HORIZONTAL_ALIGNMENT_RIGHT, 5)
	right.add_child(kills_label)
	right.add_child(crystal_label)
	buff_row = UI.hbox(6)
	buff_row.alignment = BoxContainer.ALIGNMENT_END
	buff_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(buff_row)
	buff_label = UI.label("", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 5)
	right.add_child(buff_label)

	var indicators = Indicators.new()
	indicators.world = world
	root.add_child(indicators)
	if world.mode.get("minimap", false):  # Test Lab: Tab opens the map overlay (under the menus)
		minimap = Minimap.new()
		minimap.world = world
		root.add_child(minimap)
		# ...and a small minimap sits in the top-right corner while it's closed; the kills,
		# crystals and buff icons move down below it.
		minimap_corner = Minimap.new()
		minimap_corner.world = world
		minimap_corner.corner = true
		minimap_corner.source = minimap
		root.add_child(minimap_corner)
		right.offset_top = Minimap.CORNER_TOP + Minimap.CORNER_SIZE + 8.0

	# Weapons, bottom-right: one icon per slot (empty slots dimmed), level in the corner
	var wbox := UI.vbox(2)
	wbox.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	wbox.offset_right = -12
	wbox.offset_bottom = -12 - XP_BAR_H
	wbox.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	wbox.grow_vertical = Control.GROW_DIRECTION_BEGIN
	wbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wbox)
	wbox.add_child(UI.label("WEAPONS", 12, Color("9fc3ff"), HORIZONTAL_ALIGNMENT_RIGHT, 3))
	weapon_row = UI.hbox(3)
	weapon_row.alignment = BoxContainer.ALIGNMENT_END
	weapon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wbox.add_child(weapon_row)

	# Health, bottom-left: the numbers (and any shield) centred above a globe of red liquid
	var hcol := UI.vbox(0)
	hcol.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hcol.offset_left = 10
	hcol.offset_bottom = -8 - XP_BAR_H
	hcol.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hcol)
	shield_label = UI.label("", 14, Color("8fb8ff"), HORIZONTAL_ALIGNMENT_CENTER, 4)
	shield_label.visible = false
	hcol.add_child(shield_label)
	health_label = UI.label("", 22, UI.C_TEXT if UI.c() else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 5)
	hcol.add_child(health_label)
	if UI.c():  # the terminal skin: a segmented bar, with the level under it
		health_globe = HpBar.new()
		hcol.add_child(health_globe)
		level_label.get_parent().remove_child(level_label)
		level_label.custom_minimum_size = Vector2(0, 26)
		hcol.add_child(level_label)
		hcol.offset_left = 18
	else:
		health_globe = HealthGlobe.new()
		health_globe.custom_minimum_size = Vector2(112, 112)
		hcol.add_child(health_globe)

	# Generic traits taken this run: icons grouped by rarity, left edge, vertically centred
	trait_box = UI.vbox(6)
	trait_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	trait_box.offset_left = 12
	trait_box.offset_top = -30.0  # centred a little high: a long list stays clear of the health globe
	trait_box.offset_bottom = -30.0
	trait_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	trait_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(trait_box)
	trait_toggle = Button.new()
	trait_toggle.text = "<"
	trait_toggle.flat = true
	trait_toggle.focus_mode = Control.FOCUS_NONE
	trait_toggle.tooltip_text = Loc.t("Hide or show your traits")
	trait_toggle.custom_minimum_size = Vector2(28, 22)
	trait_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	trait_toggle.add_theme_font_size_override("font_size", 16)
	trait_toggle.add_theme_color_override("font_color", Color(0.85, 0.85, 0.95, 0.85))
	trait_toggle.visible = false
	trait_toggle.pressed.connect(_toggle_traits)
	trait_box.add_child(trait_toggle)
	trait_list = UI.vbox(6)
	trait_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trait_box.add_child(trait_list)

	# Dodge cooldown, bottom-centre (weapons bottom-right)
	var dodge := DodgeMeter.new()
	dodge.world = world
	dodge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	dodge.offset_left = -38
	dodge.offset_right = 38
	dodge.offset_top = -102 - XP_BAR_H
	dodge.offset_bottom = -10 - XP_BAR_H
	root.add_child(dodge)

	# Rizzi's Payday coin meter, just right of the dodge button (Test Lab)
	var rz: Array = world.player.hero_traits.filter(func(t): return String(t).begins_with("rz_"))
	if not rz.is_empty() and bool(world.mode.get("rizzi_payday", false)):
		var payday := PaydayMeter.new()
		payday.world = world
		payday.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		payday.offset_left = 48
		payday.offset_right = 198
		payday.offset_top = -78 - XP_BAR_H
		payday.offset_bottom = -38 - XP_BAR_H
		root.add_child(payday)

	banner = UI.label("", 28, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 6)
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner.offset_left = -400
	banner.offset_right = 400
	banner.offset_top = 130
	banner.offset_bottom = 170
	banner.modulate.a = 0.0
	root.add_child(banner)

	boss_box = UI.vbox(2)
	boss_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	boss_box.offset_left = -280
	boss_box.offset_right = 280
	boss_box.offset_top = 96 if UI.c() else 62
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.visible = false
	root.add_child(boss_box)
	boss_name = UI.label("", 18, Color("e0b3ff"), HORIZONTAL_ALIGNMENT_CENTER, 5)
	boss_box.add_child(boss_name)
	boss_bar = ProgressBar.new()
	boss_bar.show_percentage = false
	boss_bar.custom_minimum_size = Vector2(560, 16)
	boss_bar.add_theme_stylebox_override("background", UI.style(Color(0, 0, 0, 0.7), Color("ffd36b"), 4, 2, 0.0))
	boss_bar.add_theme_stylebox_override("fill", UI.style(Color("b0303a"), Color(0, 0, 0, 0), 4, 0, 0.0))
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.add_child(boss_bar)

	# Running event: name and time left, a progress bar, and what's left to do
	event_box = UI.vbox(2)
	event_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	event_box.offset_left = -230
	event_box.offset_right = 230
	event_box.offset_top = 96 if UI.c() else 62
	event_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	event_box.visible = false
	root.add_child(event_box)
	event_title = UI.label("", 20 if UI.c() else 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 5)
	event_box.add_child(event_title)
	event_bar = ProgressBar.new()
	event_bar.show_percentage = false
	event_bar.custom_minimum_size = Vector2(460, 12)
	event_bar.add_theme_stylebox_override("background", UI.style(Color(0, 0, 0, 0.7), Color(1, 1, 1, 0.25), 4, 1, 0.0))
	event_fill = UI.style(Color.WHITE, Color(0, 0, 0, 0), 4, 0, 0.0)
	event_bar.add_theme_stylebox_override("fill", event_fill)
	event_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	event_box.add_child(event_bar)
	event_info = UI.label("", 14, Color(0.88, 0.9, 0.97), HORIZONTAL_ALIGNMENT_CENTER, 4)
	event_box.add_child(event_info)

	# Hover tooltip for the trait and weapon icons (added last so it draws over the HUD)
	tooltip = PanelContainer.new()
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip.visible = false
	tooltip.z_index = 100
	root.add_child(tooltip)


func _exit_tree() -> void:
	if skin_owner == self:  # (an older run's HUD can be freed after a newer one has set its skin)
		UI.skin = ""  # the terminal look belongs to the run; the desktop screens built next are plain
		skin_owner = null


func show_boss_bar(boss_title: String) -> void:
	boss_name.text = boss_title
	boss_box.visible = true
	time_label.add_theme_color_override("font_color", Color("ff6b6b"))


func _process(delta: float) -> void:
	if world == null or world.player == null:
		return
	var p = world.player
	xp_bar.value = p.xp / p.xp_next * 100.0
	level_label.text = Loc.t("LV %d") % p.level
	time_label.text = UI.fmt_time(world.time)
	kills_label.text = Loc.t("Kills  %d") % world.kills
	crystal_label.text = Loc.t("Crystals  %d") % world.crystals_found
	_update_weapons(p)
	_update_traits(p)
	health_globe.ratio = clampf(p.hp / p.max_hp, 0.0, 1.0)
	health_globe.shield_ratio = clampf(p.shield / p.max_hp, 0.0, 1.0)
	health_label.text = "%d / %d" % [mini(ceili(maxf(0.0, p.hp)), roundi(p.max_hp)), roundi(p.max_hp)]  # (216.4 max read 217 / 216)
	shield_label.visible = p.shield > 0.0
	shield_label.text = Loc.t("+%d shield") % ceili(p.shield)
	_place_tooltip()
	_update_buffs(p)
	var buff_lines: PackedStringArray = []
	for tid in world.tokens_found:
		buff_lines.append(GameData.currency_text(tid, world.tokens_found[tid]))
	buff_label.text = "\n".join(buff_lines)
	if boss_box.visible and world.boss != null:
		var b = world.boss
		boss_bar.value = clampf(b.hp / b.max_hp, 0.0, 1.0) * 100.0
		boss_name.text = "%s%s" % [world.boss_def["name"], Loc.t("  -  ENRAGED") if b.enraged else ""]
		if world.boss_defeated:
			boss_box.visible = false
	if banner_time > 0.0:
		banner_time -= delta
		banner.modulate.a = clampf(banner_time, 0.0, 1.0)
	if vault_alert_time > 0.0 and vault_alert != null:
		vault_alert_time -= delta
		vault_alert.modulate.a = clampf(vault_alert_time, 0.0, 1.0)
		if vault_alert_time <= 0.0:
			vault_alert.visible = false
	_update_event_box()
	_update_event_panel()


func _update_event_box() -> void:
	var s = world.events.active_site() if world.events != null else null
	event_box.visible = s != null and s.state == "active" and not boss_box.visible
	if not event_box.visible:
		return
	event_title.text = "%s   %ds" % [s.title(), ceili(maxf(0.0, s.time_left))]
	event_title.add_theme_color_override("font_color", s.color.lightened(0.2))
	event_fill.bg_color = s.color
	event_bar.value = s.progress_ratio() * 100.0
	event_info.text = s.progress_text()


## The event's name and task in a slim panel on the right edge. It appears when you first get
## close to the event, stays while the event runs, hides while you are more than
## GameData.EVENT_PANEL_DIST from the event's edge (and comes back when you return), and goes
## away when the event ends.
func show_event_notice(site) -> void:
	event_panel_site = site
	_build_event_panel(site)
	Sfx.play("trait")


func _build_event_panel(site) -> void:
	if event_panel != null:
		event_panel.queue_free()
	var col: Color = site.color
	event_panel = PanelContainer.new()
	event_panel.add_theme_stylebox_override("panel", UI.style(Color(0.05, 0.05, 0.09, 0.82), col, 10, 2, 10.0))
	event_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	event_panel.offset_right = -12
	event_panel.offset_left = -12 - EVENT_PANEL_W
	event_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	event_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	if minimap_corner != null:  # the kills, crystals and buffs now sit lower, under the corner map
		event_panel.offset_top += 120.0
		event_panel.offset_bottom += 120.0
	event_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	event_panel.set_meta("state", site.state)
	root.add_child(event_panel)
	var v := UI.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	event_panel.add_child(v)
	v.add_child(UI.label("EVENT", 11, col.lightened(0.3), HORIZONTAL_ALIGNMENT_LEFT, 3))
	v.add_child(UI.wrap_label(site.title(), 18, col.lightened(0.15)))
	v.add_child(UI.wrap_label(site.task_text(), 14, Color.WHITE))
	var hint := Loc.t("%s  Time limit %ds.") % [site.def["start_hint"], roundi(float(site.def["time"]))] if site.state == "idle" else Loc.t("It has begun!")
	v.add_child(UI.wrap_label(hint, 12, UI.MUTED))
	v.add_child(UI.wrap_label("Reward: an Event Chest.", 12, GameData.EVENT_TRAIT_COLOR.lightened(0.3)))


func _update_event_panel() -> void:
	if event_panel == null:
		return
	var s = event_panel_site
	if s == null or not is_instance_valid(s) or not s.is_live():
		event_panel.queue_free()
		event_panel = null
		event_panel_site = null
		return
	if event_panel.get_meta("state") != s.state:  # the task started: refresh the hint
		_build_event_panel(s)
	var d: float = s.trigger_dist(world.player.position)
	event_panel.visible = d < s.radius + GameData.EVENT_PANEL_DIST and mode == ""


## Rebuilds the weapon icons when a weapon is added, levels up or gains a trait: held weapons
## in the order taken, then dimmed empty slots up to the weapon limit.
func _update_weapons(p) -> void:
	var parts: PackedStringArray = []
	for wid in p.weapons:
		var w = p.weapons[wid]
		parts.append("%s:%d:%d:%d" % [wid, w.level, w.traits.size(), w.event_traits.size()])
	var key := ",".join(parts)
	if key == weapon_key:
		return
	weapon_key = key
	for ch in weapon_row.get_children():
		ch.queue_free()
	# Two ranged slots, then the melee-only slot
	for melee in [false, true]:
		var held: Array = p.weapons.keys().filter(func(wid): return GameData.is_melee(wid) == melee)
		for wid in held:
			var w = p.weapons[wid]
			var icon := WeaponSlot.new()
			icon.weapon_id = wid
			icon.level = w.level
			icon.maxed = w.level >= w.max_level()
			icon.traits = w.traits.size()
			icon.event_traits = w.event_traits.size()
			icon.melee_slot = melee
			icon.custom_minimum_size = Vector2(WEAPON_ICON_SIZE + WeaponSlot.star_width(WEAPON_ICON_SIZE), WEAPON_ICON_SIZE)
			weapon_row.add_child(icon)
			_hoverable(icon)
		for i in maxi(0, (p.MAX_MELEE if melee else p.MAX_RANGED) - held.size()):
			var slot := WeaponSlot.new()
			slot.empty = true
			slot.melee_slot = melee
			slot.custom_minimum_size = Vector2(WEAPON_ICON_SIZE + WeaponSlot.star_width(WEAPON_ICON_SIZE), WEAPON_ICON_SIZE)
			weapon_row.add_child(slot)
			_hoverable(slot)


## Tooltip contents for a weapon icon: [colour, title, subtitle, rows, note].
func _weapon_tooltip(icon) -> Array:
	var p = world.player
	if icon.empty and icon.melee_slot:
		return [Color("8a94a8"), "Empty melee slot", "Melee weapons only", [],
			"A melee weapon (Riot Shield, Great-Axe or Duelist's Rapier) can be offered on level up to fill it."]
	if icon.empty:
		var free: int = p.MAX_RANGED - p.weapon_count(false)
		return [Color("8a94a8"), "Empty ranged slot", Loc.t("%d of %d ranged slots free") % [free, p.MAX_RANGED], [],
			"New ranged weapons can be offered on level up until both ranged slots are full."]
	var wid: String = icon.weapon_id
	var w = p.weapons[wid]
	var wd: Dictionary = GameData.WEAPONS[wid]
	var rows: Array = []
	var names: PackedStringArray = []
	for t in w.traits:
		names.append(GameData.find_trait(wid, t)["name"])
	rows.append(["Traits", ", ".join(names) if not names.is_empty() else "None yet"])
	var evn: PackedStringArray = []
	for t in w.event_traits:
		evn.append(GameData.find_event_trait(wid, t)["name"])
	rows.append(["Event traits", "%s  (%d / %d)" % [", ".join(evn) if not evn.is_empty() else "None yet", w.event_traits.size(), GameData.EVENT_TRAIT_SLOTS]])
	var tiers := GameData.trait_tiers(wid)
	rows.append(["Trait tiers", Loc.t("%d / %d taken") % [w.traits.size(), tiers] if w.traits.size() < tiers else Loc.t("All taken")])
	rows.append(["This run", Loc.t("%d kills, %s damage") % [w.run_kills, _short_num(w.run_damage)]])
	rows.append(["Best hit", _short_num(w.run_best_hit)])
	var sub := Loc.t("%s weapon   -   Level %d / %d%s") % ["Melee" if GameData.is_melee(wid) else "Ranged", w.level, w.max_level(), Loc.t("  (max)") if w.level >= w.max_level() else ""]
	return [WeaponIcon.color_of(wid), wd["name"], sub, rows, wd["desc"]]


## 1200 -> "1,200"
func _comma(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


func _short_num(v: float) -> String:
	if v >= 1000000.0:
		return "%.2fM" % (v / 1000000.0)
	if v >= 10000.0:
		return "%.1fk" % (v / 1000.0)
	return str(roundi(v))


# --- Icon tooltips -------------------------------------------------------------------

## Lets the mouse hover an icon to show its tooltip.
func _hoverable(icon: Control) -> void:
	icon.mouse_filter = Control.MOUSE_FILTER_PASS
	icon.mouse_entered.connect(_show_tooltip.bind(icon))
	icon.mouse_exited.connect(_hide_tooltip.bind(icon))


func _show_tooltip(icon: Control) -> void:
	var p = world.player
	for c in tooltip.get_children():
		tooltip.remove_child(c)
		c.queue_free()
	var col: Color
	var title: String
	var sub: String
	var rows: Array = []
	var note := ""
	if icon is BuffIcon:
		var info := _buff_tooltip(icon)
		col = info[0]
		title = info[1]
		sub = info[2]
		rows = info[3]
		note = info[4]
	elif icon is WeaponSlot:
		var info := _weapon_tooltip(icon)
		col = info[0]
		title = info[1]
		sub = info[2]
		rows = info[3]
		note = info[4]
	else:
		var gid: String = icon.trait_id
		var g: Dictionary = GameData.GENERIC_TRAITS[gid]
		var tier: int = icon.tier
		var counts: Array = p.generic_tiers.get(gid, [0, 0, 0, 0])
		col = GameData.GENERIC_TIER_COLORS[tier]
		title = g["name"]
		sub = Loc.t("%s trait   -   Taken %d time%s") % [GameData.GENERIC_TIER_NAMES[tier], counts[tier], Loc.s(counts[tier])]
		rows.append(["Per pick", GameData.describe_mods(g["tiers"][tier])])
		rows.append(["From these", _mods_text(g["tiers"][tier], counts[tier])])
		var total := {}
		var picks := 0
		for t in counts.size():
			GameData.add_mods(total, g["tiers"][t], counts[t])
			picks += counts[t]
		if picks > counts[tier]:  # also taken at other rarities: show the combined total
			rows.append([Loc.t("All %d picks") % picks, GameData.describe_mods(total)])
		note = "Stackable: can be offered again at any rarity."
	tooltip.add_theme_stylebox_override("panel", UI.style(Color(0.04, 0.05, 0.09, 0.95), col, 10, 2, 12.0))
	tooltip.custom_minimum_size.x = TOOLTIP_W
	var v := UI.vbox(5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip.add_child(v)
	v.add_child(UI.label(title, 19, col.lightened(0.35), HORIZONTAL_ALIGNMENT_LEFT, 3))
	v.add_child(UI.label(sub, 13, UI.GOLD))
	if not rows.is_empty():
		v.add_child(HSeparator.new())
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 3)
		v.add_child(grid)
		for r in rows:
			var key := UI.label(r[0], 13, UI.MUTED)
			key.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			grid.add_child(key)
			var val := UI.wrap_label(r[1], 13, Color.WHITE)
			val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(val)
	if note != "":
		v.add_child(UI.wrap_label(note, 12, UI.MUTED))
	tooltip_icon = icon
	tooltip.visible = true
	tooltip.modulate.a = 0.0  # placed and faded in once the wrapped text has its height
	_place_tooltip()


## Hides the tooltip; with `icon`, only if it is showing that icon (a late exit can't hide a newer one).
func _hide_tooltip(icon: Control = null) -> void:
	if icon != null and icon != tooltip_icon:
		return
	tooltip_icon = null
	tooltip.visible = false


## Keeps the tooltip beside its icon (right of it, or left / above when there's no room).
## Hides it if the icon went away (icons are rebuilt when traits or weapons change).
func _place_tooltip() -> void:
	if not tooltip.visible:
		return
	if not is_instance_valid(tooltip_icon) or tooltip_icon.is_queued_for_deletion() or not tooltip_icon.is_visible_in_tree():
		_hide_tooltip()
		return
	tooltip.reset_size()
	var screen := root.get_viewport_rect().size
	var r := tooltip_icon.get_global_rect()
	var sz := tooltip.size
	var pos := Vector2(r.end.x + 8, r.position.y)
	if pos.x + sz.x > screen.x - 8:
		pos.x = r.position.x - 8 - sz.x
	if pos.y + sz.y > screen.y - 8:  # near the bottom (weapons): sit above the icon instead
		pos.y = r.position.y - 8 - sz.y
	pos.x = clampf(pos.x, 8, maxf(8, screen.x - sz.x - 8))
	pos.y = clampf(pos.y, 8, maxf(8, screen.y - sz.y - 8))
	tooltip.position = pos
	tooltip.modulate.a = minf(1.0, tooltip.modulate.a + 0.34)


func _mods_text(mods: Dictionary, times: int) -> String:
	if times <= 0:
		return "None"
	var m := {}
	GameData.add_mods(m, mods, times)
	return GameData.describe_mods(m)


## Rebuilds the buff icons when the set of active shrine buffs changes (fixed POWERUPS order),
## and keeps a buff's open tooltip ticking with its time left.
func _update_buffs(p) -> void:
	var ids: Array = GameData.POWERUPS.keys().filter(func(id): return p.buffs.has(id))
	var key := ",".join(ids)
	if key != buff_key:
		buff_key = key
		for ch in buff_row.get_children():
			ch.queue_free()
		for id in ids:
			var icon := BuffIcon.new()
			icon.buff_id = id
			icon.player = p
			icon.custom_minimum_size = Vector2(BUFF_ICON_SIZE, BUFF_ICON_SIZE)
			buff_row.add_child(icon)
			_hoverable(icon)
	if tooltip.visible and is_instance_valid(tooltip_icon) and tooltip_icon is BuffIcon:
		var secs := ceili(tooltip_icon.time_left())
		if secs != buff_tip_secs:
			buff_tip_secs = secs
			_show_tooltip(tooltip_icon)


## Tooltip for a shrine buff icon: [colour, title, subtitle, rows, note].
func _buff_tooltip(icon) -> Array:
	var def: Dictionary = GameData.POWERUPS[icon.buff_id]
	var left: float = icon.time_left()
	var full: float = float(world.player.buff_max.get(icon.buff_id, left))
	var rows: Array = [["Effect", def["desc"]], ["Time left", Loc.t("%ds of %ds") % [ceili(left), roundi(full)]]]
	return [def["color"], def["name"], Loc.t("From the %s") % def.get("shrine", def["name"]), rows,
		"Using another shrine of this kind starts its timer again."]


## Rebuilds the trait icons when the taken traits change: one group per rarity (rarest on
## top), each a grid of icons with the times taken at that rarity in the corner.
func _update_traits(p) -> void:
	var key := str(p.generic_tiers)
	if key == trait_key:
		return
	trait_key = key
	for ch in trait_list.get_children():
		ch.queue_free()
	trait_toggle.visible = not p.generic_tiers.is_empty()
	for tier in range(GameData.GENERIC_TIER_NAMES.size() - 1, -1, -1):
		var ids: Array = []
		for gid in GameData.GENERIC_TRAITS:  # fixed order, so icons don't jump around
			if p.generic_tiers.has(gid) and p.generic_tiers[gid][tier] > 0:
				ids.append(gid)
		if ids.is_empty():
			continue
		var col: Color = GameData.GENERIC_TIER_COLORS[tier]
		var group := UI.vbox(2)
		group.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trait_list.add_child(group)
		group.add_child(UI.label(GameData.GENERIC_TIER_NAMES[tier].to_upper(), 12, col.lightened(0.35), HORIZONTAL_ALIGNMENT_LEFT, 3))
		var grid := GridContainer.new()
		grid.columns = TRAIT_COLUMNS
		grid.add_theme_constant_override("h_separation", 3)
		grid.add_theme_constant_override("v_separation", 1)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		group.add_child(grid)
		for gid in ids:
			var icon := TraitIcon.new()
			icon.trait_id = gid
			icon.tier = tier
			icon.count = p.generic_tiers[gid][tier]
			icon.custom_minimum_size = Vector2(TRAIT_ICON_SIZE, TRAIT_ICON_SIZE)
			grid.add_child(icon)
			_hoverable(icon)


func _toggle_traits() -> void:
	traits_collapsed = not traits_collapsed
	trait_list.visible = not traits_collapsed
	trait_toggle.text = ">" if traits_collapsed else "<"


func show_banner(text: String, sound: String = "") -> void:
	if sound != "":
		Sfx.play(sound)
	banner.text = text
	banner_time = 3.0
	banner.modulate.a = 1.0


## The Vault Guardian's spawn popup: a gold framed card under the banner line, for about 5 s.
func show_vault_alert() -> void:
	Sfx.play("warning")
	if vault_alert == null:
		var col: Color = GameData.VAULT_COLOR
		vault_alert = PanelContainer.new()
		vault_alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vault_alert.add_theme_stylebox_override("panel", UI.style(Color(0.09, 0.07, 0.03, 0.92), col, 12, 3, 12.0))
		vault_alert.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		vault_alert.offset_left = -230
		vault_alert.offset_right = 230
		vault_alert.offset_top = 190
		var v := UI.vbox(2)
		vault_alert.add_child(v)
		v.add_child(UI.label("VAULT GUARDIAN", 26, col, HORIZONTAL_ALIGNMENT_CENTER, 5))
		var sub := UI.wrap_label(Loc.t("A gold chest on your map marks it. Kill it before it slips away for a Grand Chest.") if world.tier_chests else Loc.t("A gold chest on your map marks it. Kill it before it slips away for a pick of three event traits."), 14, Color(0.9, 0.86, 0.72), HORIZONTAL_ALIGNMENT_CENTER)
		sub.custom_minimum_size.x = 420
		v.add_child(sub)
		root.add_child(vault_alert)
	vault_alert.visible = true
	vault_alert.modulate.a = 1.0
	vault_alert_time = 5.0


# --- Modals ------------------------------------------------------------------------

## Space is both Dodge and "confirm", so for a moment after a menu pops up, ignore confirm
## presses: a dodge pressed as a level-up appears can't pick an upgrade by accident.
const CONFIRM_GRACE_MS := 400
var modal_opened_ms := 0


func _input(event: InputEvent) -> void:
	# Typing in a text box (the F5 feedback note, a name field) must keep its spaces.
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	# Space never picks a card (feedback item 49): it's the dodge key, so a dodge pressed around
	# a level-up could choose an upgrade. Click a card, or use 1-9 / Enter / the controller's A.
	if modal != null and (mode == "level" or mode == "trait" or mode == "reward" or mode == "chest") \
			and event is InputEventKey and (event.keycode in [KEY_SPACE, KEY_TAB] or event.physical_keycode in [KEY_SPACE, KEY_TAB]):
		get_viewport().set_input_as_handled()
		return
	if modal == null or Time.get_ticks_msec() - modal_opened_ms > CONFIRM_GRACE_MS:
		return
	if event.is_action("ui_accept") or event.is_action("dodge"):
		get_viewport().set_input_as_handled()


func _open_modal(dim: float = 0.6) -> VBoxContainer:
	_close_modal()
	modal_opened_ms = Time.get_ticks_msec()
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, dim)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(shade)
	modal = shade
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := UI.panel()
	center.add_child(panel)
	var v := UI.vbox(14)
	panel.add_child(v)
	return v


func _close_modal() -> void:
	if modal:
		modal.queue_free()
		modal = null
	mode = ""
	option_actions.clear()
	card_banish.clear()
	card_echo.clear()
	reroll_action = null


## quiet = redrawn after a Reroll or Banish (no level-up sound, no confirm grace reset).
## trait_source = this is a Weapon Trait pick: "chest" (a
## Trait Chest); "" for a normal level-up.
func show_level_up(options: Array, quiet: bool = false, trait_source: String = "") -> void:
	var from_trait := mode == "trait"  # coming back from the trait screen isn't a new level
	if not from_trait:
		level_source = trait_source
	var v := _open_modal(0.5)
	if not from_trait and not quiet:
		Sfx.play("level_up")
	mode = "level"
	if level_source == "weapon":  # a weapon reward (new weapon or weapon level)
		var wt: Array = world.weapon_reward_text()
		v.add_child(UI.label(wt[0], 40, Color("6fa8ff"), HORIZONTAL_ALIGNMENT_CENTER, 4))
		v.add_child(UI.label(wt[1], 17, Color(0.9, 0.92, 0.98), HORIZONTAL_ALIGNMENT_CENTER))
	elif level_source != "":
		v.add_child(UI.label("WEAPON TRAIT!", 40, GameData.TRAIT_CHEST_COLOR, HORIZONTAL_ALIGNMENT_CENTER, 4))
		v.add_child(UI.label(Loc.t("Trait Chest: pick a weapon to get its next trait."), 17, Color(0.9, 0.92, 0.98), HORIZONTAL_ALIGNMENT_CENTER))
	else:
		v.add_child(UI.label("LEVEL UP!", 40, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 4))
	var all_banished: bool = not options.is_empty() and options.all(func(o): return o.get("banished", false))
	if options.is_empty() or all_banished:  # every card was banished: nothing to take, just move on
		for i in options.size():  # the crossed-out cards stay on screen
			v.add_child(_banished_card(options[i], i, options))
		v.add_child(UI.label(Loc.t("Every card was banished."), 17, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
		var cont := UI.button("Continue", 20, Color("3a6fd8"))
		cont.custom_minimum_size.x = 320
		cont.pressed.connect(func():
			if mode != "level":
				return
			_close_modal()  # (the window must go before the world moves on, or it stays up)
			world.skip_empty_offer())
		v.add_child(cont)
		var rbar := _consumable_bar("level")
		if rbar != null:
			v.add_child(rbar)
		cont.call_deferred("grab_focus")
		return
	var hint := Loc.t("Choose an upgrade   (keys 1-%d)") % options.size()
	if world.consumable_left("banish") > 0:
		hint += Loc.t("      Shift+N: Banish")
	if world.consumable_left("echo") > 0:
		hint += Loc.t("      Ctrl+N: Echo")
	v.add_child(UI.label(hint, 15, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var first: Button = null
	for i in options.size():
		if options[i].get("banished", false):
			v.add_child(_banished_card(options[i], i, options))
			continue
		var b := _option_button(options[i], i, options)
		var tools := _card_tools(options[i], i)
		if tools == null:
			v.add_child(b)
		else:
			var line := UI.hbox(8)
			line.add_child(b)
			line.add_child(tools)
			v.add_child(line)
		if first == null:
			first = b
	var bar := _consumable_bar("level")
	if bar != null:
		v.add_child(bar)
	if first != null:
		first.call_deferred("grab_focus")


# --- Consumables on level-up cards and Event Chests --------------------------------------
# Reroll is one button for the whole offer (R). Banish and Echo sit beside each card, so each
# card can say why it can't be banished or echoed: Shift+N banishes card N, Ctrl+N echoes it.

var card_banish: Array = []  # index -> Callable (or null when disabled), for Shift+N
var card_echo: Array = []    # index -> Callable (or null), for Ctrl+N
var reroll_action = null     # Callable, or null when Reroll can't be used
var level_source := ""       # the level-up menu on screen is a Weapon Trait pick ("chest")


func _consumable_button(id: String, text: String, ok_reason: Array, action: Callable, size: Vector2) -> Button:
	var c: Dictionary = GameData.CONSUMABLES[id]
	var b := UI.button(text, 14, c["color"].darkened(0.25))
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE  # keyboard focus stays on the cards; shortcuts use these
	b.disabled = not ok_reason[0]
	b.tooltip_text = "%s: %s" % [c["name"], ok_reason[1]]
	b.pressed.connect(action)
	return b


## Banish / Echo buttons for card `i`, or null when you own neither.
func _card_tools(o: Dictionary, i: int) -> Control:
	while card_banish.size() <= i:
		card_banish.append(null)
		card_echo.append(null)
	var has_b: bool = world.consumable_left("banish") > 0
	var has_e: bool = world.consumable_left("echo") > 0
	if not has_b and not has_e:
		return null
	var col := UI.vbox(6)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	if has_b:
		var check: Array = world.use_banish_check(o)
		var act := func():
			if mode == "level":
				world.banish_card(i)
		var b := _consumable_button("banish", Loc.t("Banish x%d") % world.consumable_left("banish"), [check[0], Loc.t("%s  (Shift+%d)") % [check[1], i + 1]], act, Vector2(118, 36))
		col.add_child(b)
		card_banish[i] = act if check[0] else null
	if has_e:
		var echeck: Array = world.use_echo_check(o)
		var eact := func():
			if mode == "level":
				_choose(o, true)
		var e := _consumable_button("echo", Loc.t("Echo x%d") % world.consumable_left("echo"), [echeck[0], Loc.t("%s  (Ctrl+%d)") % [echeck[1], i + 1]], eact, Vector2(118, 36))
		col.add_child(e)
		card_echo[i] = eact if echeck[0] else null
	return col


## The Reroll button row (plus how many you own), or null when you own no consumables.
## kind = "level" (level-up offer) or "reward" (Event Chest).
func _consumable_bar(kind: String) -> Control:
	var any := false
	for id in GameData.CONSUMABLE_ORDER:
		if world.consumable_left(id) > 0:
			any = true
	if not any:
		return null
	var row := UI.hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if world.consumable_left("reroll") > 0:
		var check: Array = world.reroll_check() if kind == "level" else world.reward_reroll_check()
		var act := func():
			if mode == kind:
				if kind == "level":
					world.reroll_offer()
				else:
					world.reroll_reward()
		row.add_child(_consumable_button("reroll", Loc.t("Reroll x%d   (R)") % world.consumable_left("reroll"), check, act, Vector2(190, 40)))
		reroll_action = act if check[0] else null
	var left_text: PackedStringArray = []
	for id in GameData.CONSUMABLE_ORDER:
		if world.consumable_left(id) > 0:
			left_text.append("%s %d" % [GameData.CONSUMABLES[id]["short"], world.consumable_left(id)])
	row.add_child(UI.label(Loc.t("Owned:  ") + "   ".join(left_text), 14, UI.MUTED))
	return row


func _option_button(o: Dictionary, index: int, all_options: Array) -> Button:
	var info := _describe_option(o)
	var b := UI.button("", 18, info[3])
	b.custom_minimum_size = Vector2(540, 82)
	var inner := UI.vbox(4)
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 18
	inner.offset_right = -18
	inner.offset_top = 10
	inner.offset_bottom = -10
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(inner)
	var row := UI.hbox()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(row)
	var title := UI.label("%d.  %s" % [index + 1, info[0]], 21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	row.add_child(UI.label(info[1], 15, UI.GOLD))
	var desc := UI.wrap_label(info[2], 15, Color(0.82, 0.86, 0.96))
	desc.custom_minimum_size.x = b.custom_minimum_size.x - 36.0
	inner.add_child(desc)
	_fit_height(b, inner, 20.0)
	var action := func():
		if o["kind"] == "trait":
			show_trait_choice(o, all_options)
		else:
			_choose(o)
	b.pressed.connect(action)
	option_actions.append(action)
	return b


## A banished card: the same card, dimmed and not pickable, struck through with BANISHED! on it.
## Its number key does nothing; Reroll still replaces it.
func _banished_card(o: Dictionary, i: int, all_options: Array) -> Button:
	var b := _option_button(o, i, all_options)
	b.disabled = true
	b.modulate = Color(1, 1, 1, 0.55)
	option_actions[option_actions.size() - 1] = func(): pass
	while card_banish.size() <= i:  # no Banish / Echo shortcuts on it
		card_banish.append(null)
		card_echo.append(null)
	card_banish[i] = null
	card_echo[i] = null
	var strike := ColorRect.new()
	strike.color = Color(0.9, 0.2, 0.2, 0.95)
	strike.anchor_left = 0.0
	strike.anchor_right = 1.0
	strike.anchor_top = 0.5
	strike.anchor_bottom = 0.5
	strike.offset_left = 10
	strike.offset_right = -10
	strike.offset_top = -2
	strike.offset_bottom = 2
	strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(strike)
	var stamp := UI.label(Loc.t("BANISHED!"), 34, Color(1.0, 0.3, 0.3), HORIZONTAL_ALIGNMENT_CENTER, 4)
	stamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(stamp)
	return b


## Buttons don't grow to fit their children, so grow the card whenever its content (wrapped
## description text) needs more height than the card's minimum. pad = top + bottom margins.
func _fit_height(b: Button, inner: Control, pad: float) -> void:
	var base := b.custom_minimum_size.y
	var fit := func():
		b.custom_minimum_size.y = maxf(base, inner.get_combined_minimum_size().y + pad)
	inner.minimum_size_changed.connect(fit)
	fit.call()


func _describe_option(o: Dictionary) -> Array:
	match o["kind"]:
		"weapon":
			var w: Dictionary = GameData.WEAPONS[o["id"]]
			var lv: int = o["level"]
			if lv == 1:
				return [w["name"], "NEW MELEE WEAPON" if GameData.is_melee(o["id"]) else "NEW WEAPON", w["desc"], Color("3a6fd8")]
			return [w["name"], Loc.t("LEVEL %d") % lv, GameData.describe_step(o["id"], GameData.step_for_level(o["id"], lv)), Color("3a6fd8")]
		"trait":
			var tw: Dictionary = GameData.WEAPONS[o["id"]]
			var choices: Array = GameData.tier_choices(o["id"], o["tier"])
			var names: PackedStringArray = []
			for c in choices:
				names.append(c["name"])
			return [tw["name"], Loc.t("TRAIT TIER %d / %d") % [int(o["tier"]) + 1, GameData.trait_tiers(o["id"])], Loc.t("Choose:  %s") % ",  ".join(names), Color("c08a2b")]
		"generic":
			var g: Dictionary = GameData.GENERIC_TRAITS[o["id"]]
			var tier: int = o["tier"]
			return [g["name"], Loc.t("%s TRAIT") % GameData.GENERIC_TIER_NAMES[tier].to_upper(), GameData.describe_mods(g["tiers"][tier]), GameData.GENERIC_TIER_COLORS[tier]]
		"heal":
			return ["Hearty Meal", "", "Restore 30% HP", Color("c0453b")]
		"crystals":
			return ["Crystal Cache", "", "+15 crystals", Color("b04fa0")]
	return ["?", "", "", Color.GRAY]


func _choose(o: Dictionary, echo: bool = false) -> void:
	if mode != "level":
		return
	_close_modal()
	world.choose_upgrade(o, echo)


## Second step of a "Weapon Trait" pick: choose one of the traits for this tier.
func show_trait_choice(o: Dictionary, all_options: Array) -> void:
	var v := _open_modal(0.55)
	mode = "trait"
	var wid: String = o["id"]
	var tier: int = o["tier"]
	var w: Dictionary = GameData.WEAPONS[wid]
	v.add_child(UI.label("WEAPON TRAIT", 40, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 4))
	var choices: Array = GameData.tier_choices(wid, tier)
	v.add_child(UI.label(Loc.t("%s: trait tier %d of %d.  Choose one  (keys 1-%d)  -  this choice is permanent.") % [w["name"], tier + 1, GameData.trait_tiers(wid), choices.size()], 16, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var weapon_node = world.player.weapons.get(wid)
	if weapon_node != null and not weapon_node.traits.is_empty():
		var owned: PackedStringArray = []
		for t in weapon_node.traits:
			owned.append(GameData.find_trait(wid, t)["name"])
		v.add_child(UI.label(Loc.t("Current traits:  %s") % ", ".join(owned), 14, Color("9fe8a0"), HORIZONTAL_ALIGNMENT_CENTER))
	var pk: Dictionary = GameData.tier_package(wid, tier)  # every trait of the tier also carries stats
	if not pk.is_empty():
		v.add_child(UI.label(Loc.t("Any trait of this tier also gives the %s:  %s") % [w["name"], GameData.describe_step(wid, pk)], 15, Color("8fd3ff"), HORIZONTAL_ALIGNMENT_CENTER))
	var row := UI.hbox(18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	var first: Button = null
	for i in choices.size():
		var t: Dictionary = choices[i]
		var b := UI.button("", 18, Color("c08a2b"))
		b.custom_minimum_size = Vector2(300 if choices.size() > 2 else 320, 210)
		var inner := UI.vbox(10)
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 20
		inner.offset_right = -20
		inner.offset_top = 16
		inner.offset_bottom = -16
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(inner)
		inner.add_child(UI.label("%d" % (i + 1), 15, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
		inner.add_child(UI.label(t["name"], 26, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 3))
		var desc := UI.wrap_label(t["desc"], 17, Color(0.88, 0.9, 0.97), HORIZONTAL_ALIGNMENT_CENTER)
		desc.custom_minimum_size.x = b.custom_minimum_size.x - 40.0
		inner.add_child(desc)
		_fit_height(b, inner, 32.0)
		var action := func():
			if mode != "trait":
				return
			_close_modal()
			Sfx.play("trait")
			world.choose_upgrade({"kind": "add_trait", "id": wid, "trait": t["id"]})
		b.pressed.connect(action)
		option_actions.append(action)
		row.add_child(b)
		if first == null:
			first = b
	var back := UI.button("Back to upgrades  (Esc)", 16, Color("555c78"))
	back.custom_minimum_size = Vector2(260, 40)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	trait_back = func(): show_level_up(all_options)
	back.pressed.connect(trait_back)
	v.add_child(back)
	first.call_deferred("grab_focus")


## A tiered chest (World.chest_view): category cards, the currency choice, or what a random card
## paid. Click or keys 1-3 pick; the result screen only has Continue.
func show_chest(view: Dictionary) -> void:
	var v := _open_modal(0.6)
	mode = "chest"
	var tier: String = view["tier"]
	var col: Color = world.Chests.TIER_COLORS[tier]
	var stage: String = view["stage"]
	var rows: Array = view["rows"]
	v.add_child(UI.label(world.Chests.TIER_NAMES[tier], 40, col, HORIZONTAL_ALIGNMENT_CENTER, 4))
	var from: String = world.Chests.SOURCES[view["source"]]["name"]
	var sub_text: String = {"cards": "%s reward: take one  (keys 1-%d)" % [from, rows.size()],
		"currency": "Choose a currency  (keys 1-%d)" % rows.size(), "result": "You got:"}[stage]
	v.add_child(UI.label(sub_text, 16, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var first: Button = null
	for i in rows.size():
		var row: Dictionary = rows[i]
		var b := UI.button("", 18, col.darkened(0.45))
		b.custom_minimum_size = Vector2(540, 76)
		var inner := UI.vbox(2)
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 14
		inner.offset_right = -14
		inner.offset_top = 8
		inner.offset_bottom = -8
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(inner)
		var head := UI.hbox()
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(head)
		var title := UI.label(row["title"] if stage == "result" else "%d.  %s" % [i + 1, row["title"]], 21, col.lightened(0.3))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		if stage == "cards":
			head.add_child(UI.label("RANDOM" if row["random"] else "CHOOSE", 15, UI.GOLD if row["random"] else UI.MUTED))
		var desc := UI.wrap_label(row["desc"], 15, Color(0.88, 0.9, 0.97))
		desc.custom_minimum_size.x = 500
		inner.add_child(desc)
		_fit_height(b, inner, 16.0)
		v.add_child(b)
		if stage != "result":
			var action := func():
				if mode == "chest":
					world.pick_chest(i)
			b.pressed.connect(action)
			option_actions.append(action)
			if first == null:
				first = b
	if stage == "result":
		var cont := UI.button("Continue", 20, Color("3a6fd8"))
		cont.custom_minimum_size.x = 320
		var go := func():
			if mode == "chest":
				world.pick_chest(0)
		cont.pressed.connect(go)
		option_actions.append(go)
		v.add_child(cont)
		first = cont
	first.grab_focus.call_deferred()


func close_chest() -> void:
	_close_modal()


## Event Chest: shows up to GameData.CHEST_CHOICES traits (each for one of your guns); the
## player picks one (click, or keys 1-3). Reroll deals new cards (event traits can't be banished).
func show_event_reward(r: Dictionary, quiet: bool = false) -> void:
	var v := _open_modal(0.6)
	mode = "reward"
	if not quiet:
		Sfx.play("level_up")
	var col: Color = GameData.EVENT_TRAIT_COLOR
	var opts: Array = r["options"]
	v.add_child(UI.label(String(r.get("title", "EVENT CHEST")), 40, col, HORIZONTAL_ALIGNMENT_CENTER, 4))
	v.add_child(UI.label(Loc.t("Choose an event trait  (keys 1-%d)") % opts.size(), 16, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var first: Button = null
	for i in opts.size():
		var o: Dictionary = opts[i]
		var wid: String = o["weapon"]
		var t: Dictionary = o["trait"]
		var line := UI.hbox(10)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(line)
		var b := UI.button("", 18, col.darkened(0.45))
		b.custom_minimum_size = Vector2(540, 96)
		var inner := UI.hbox(14)
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 14
		inner.offset_right = -14
		inner.offset_top = 8
		inner.offset_bottom = -8
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(inner)
		var icon := WeaponIcon.new()
		icon.weapon_id = wid
		icon.custom_minimum_size = Vector2(64, 64)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(icon)
		var text := UI.vbox(2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(text)
		var head := UI.hbox()
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_child(head)
		var title := UI.label("%d.  %s" % [i + 1, t["name"]], 21, col.lightened(0.3))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(title)
		head.add_child(UI.label(GameData.WEAPONS[wid]["name"], 14, UI.MUTED))
		var desc := UI.wrap_label(t["desc"], 15, Color(0.88, 0.9, 0.97))
		desc.custom_minimum_size.x = 400
		text.add_child(desc)
		_fit_height(b, inner, 16.0)
		var action := func():
			if mode != "reward":
				return
			_close_modal()
			Sfx.play("trait")
			world.claim_event_reward(i)
		b.pressed.connect(action)
		option_actions.append(action)
		line.add_child(b)
		if first == null:
			first = b
		# Banish this card (the tooltip says why it is off for event traits)
		while card_banish.size() <= i:
			card_banish.append(null)
			card_echo.append(null)
		if world.consumable_left("banish") > 0:
			var check: Array = world.reward_banish_check(i)
			var bact := func():
				if mode == "reward":
					world.banish_reward(i)
			line.add_child(_consumable_button("banish", Loc.t("Banish x%d") % world.consumable_left("banish"), [check[0], Loc.t("%s  (Shift+%d)") % [check[1], i + 1]], bact, Vector2(118, 40)))
			card_banish[i] = bact if check[0] else null
	# Consumables: Reroll deals new cards; Echo can't apply here.
	var bar := _consumable_bar("reward")
	if bar != null:
		if world.consumable_left("echo") > 0:
			var tools := UI.hbox(10)
			tools.alignment = BoxContainer.ALIGNMENT_CENTER
			tools.add_child(_consumable_button("echo", Loc.t("Echo x%d") % world.consumable_left("echo"), [false, Loc.t("Event traits are one-time unlocks: they can't be applied twice.")], func(): pass, Vector2(190, 40)))
			bar.add_child(tools)
			bar.move_child(tools, 0)
		v.add_child(bar)
	first.call_deferred("grab_focus")


func show_pause() -> void:
	var v := _open_modal(0.6)
	mode = "pause"
	get_tree().paused = true
	v.add_child(UI.label("PAUSED", 40, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 4))
	v.add_child(UI.label(Loc.t("Time %s    Kills %d    Level %d") % [UI.fmt_time(world.time), world.kills, world.player.level], 17, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(Loc.t("Crystals if you leave now: %d") % world.compute_reward(false), 17, Color("ff8ee6"), HORIZONTAL_ALIGNMENT_CENTER))
	var resume := UI.button("Resume", 20, Color("3a6fd8"))
	resume.custom_minimum_size.x = 320
	resume.pressed.connect(_resume)
	v.add_child(resume)
	var stats_btn := UI.button("Stats and traits", 18, Color("555c78"))
	stats_btn.custom_minimum_size.x = 320
	stats_btn.pressed.connect(show_pause_stats)
	v.add_child(stats_btn)
	v.add_child(UI.volume_row())
	var leave := UI.button("Abandon Run (keep crystals)", 18, Color("a04040"))
	leave.pressed.connect(func():
		_close_modal()
		world.abandon_run())
	v.add_child(leave)
	resume.call_deferred("grab_focus")


## The pause menu's second page: the same character sheet as the C screen (Back or Esc returns).
func show_pause_stats() -> void:
	show_character(true)


## The character screen (feedback 76; C during a run, or the pause menu's "Stats and traits"): the
## sheet on the left, an Equipment tab and a Traits tab on the right. C or Esc closes it (or goes
## back to the pause menu when it was opened from there).
func show_character(from_pause: bool = false) -> void:
	var tab := sheet_tab
	_close_modal()
	modal_opened_ms = Time.get_ticks_msec()
	mode = "pause_stats" if from_pause else "sheet"
	get_tree().paused = true
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.3)  # light, so the run stays visible between the two panels
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(shade)
	modal = shade
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	shade.add_child(margin)
	var cols := UI.hbox(18)
	cols.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	margin.add_child(cols)
	var p = world.player
	# Left: the sheet
	var left := UI.panel(Color(0.07, 0.08, 0.13, 0.97), UI.GOLD.darkened(0.3))
	left.custom_minimum_size.x = 520
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cols.add_child(left)
	var lscroll := ScrollContainer.new()
	lscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lscroll.custom_minimum_size.y = 410
	left.add_child(lscroll)
	var title := Loc.t("%s   Level %d   %s") % [p.hero["name"], p.level, UI.fmt_time(world.time)]
	var proj: bool = p.weapons.values().any(func(w): return w.is_projectile())
	var sheet := CharacterSheet.build(title, p.hero, p.stats, sheet_sources(p), proj, GameData.HEROES[p.hero_id]["color"])
	sheet.custom_minimum_size.x = 470
	lscroll.add_child(sheet)
	# Right: tabs
	var right := UI.panel(Color(0.07, 0.08, 0.13, 0.97), Color(0.28, 0.33, 0.5))
	var gap := Control.new()  # the middle stays open: the run is still visible
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(gap)
	right.custom_minimum_size = Vector2(420, 0)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cols.add_child(right)
	var rv := UI.vbox(10)
	right.add_child(rv)
	var tabs := UI.hbox(8)
	rv.add_child(tabs)
	var body := ScrollContainer.new()
	body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.custom_minimum_size.y = 410 - 56
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := UI.vbox(8)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(content)
	var tab_buttons := {}
	var fill := func(which: String):
		sheet_tab = which
		for c in content.get_children():
			c.queue_free()
		content.add_child(_equipment_tab(p) if which == "equipment" else _traits_tab(p))
		for k in tab_buttons:
			tab_buttons[k].self_modulate = Color.WHITE if k == which else Color(0.6, 0.6, 0.7)
	for t in [["equipment", "Equipment"], ["traits", "Traits"]]:
		var tb := UI.button(t[1], 16, Color("3a6fd8"))
		tb.custom_minimum_size.x = 110
		tb.pressed.connect(func(): fill.call(t[0]))
		tab_buttons[t[0]] = tb
		tabs.add_child(tb)
	tabs.add_child(Control.new())
	tabs.get_child(tabs.get_child_count() - 1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := UI.button("Back" if from_pause else "Close (C)", 15, Color("3a6fd8"))
	back.custom_minimum_size.x = 110
	back.pressed.connect(show_pause if from_pause else _resume)
	tabs.add_child(back)
	rv.add_child(body)
	fill.call(tab)
	back.call_deferred("grab_focus")


var sheet_tab := "equipment"


## Where the sheet's numbers come from, for the hover breakdown.
func sheet_sources(p) -> Array:
	var out: Array = []
	var rank: float = (p.copies - 1) * GameData.HERO_RANK_BONUS
	if rank > 0.0:
		out.append({"name": "Hero rank", "mods": {"might_pct": rank, "max_hp_pct": rank}})
	out.append({"name": "Hero perk", "mods": p.hero["perk"]})
	out.append({"name": "Equipment", "mods": Meta.get_equipment_mods()})
	if GameData.RELICS_ENABLED:
		out.append({"name": "Toys", "mods": Meta.get_relic_mods()})
	for wid in p.weapons:
		out.append({"name": GameData.WEAPONS[wid]["name"], "mods": p.weapons[wid].trait_mods()})
	out.append({"name": "Level-up cards", "mods": p.generic_mods})
	var buff_mods := {}
	for bid in p.buffs:
		GameData.add_mods(buff_mods, GameData.POWERUPS[bid]["mods"])
	out.append({"name": "Power-ups", "mods": buff_mods})
	return out


## Right-hand tab: the six equipment slots, each item with its name and affixes.
func _equipment_tab(_p) -> Control:
	var v := UI.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for slot in GameData.EQUIP_SLOTS:
		var it := Meta.equipped_item(slot)
		var noun: String = GameData.EQUIP_SLOT_NOUNS[slot]
		if it.is_empty():
			v.add_child(UI.label("%s:  %s" % [Loc.t(noun), Loc.t("empty")], 15, UI.MUTED))
			continue
		var col: Color = GameData.RARITY_COLORS[int(it["rarity"])]
		v.add_child(UI.label(GameData.equipment_name(it), 17, col))
		for aid in GameData.affixes_by_strength(it):
			v.add_child(UI.label("   " + GameData.describe_affix(aid, float(it["affixes"][aid])), 14, Color("9fe8a0")))
		if String(it.get("unique", "")) != "":
			var u: Dictionary = GameData.EQUIPMENT_UNIQUES[it["unique"]]
			var ul := UI.wrap_label("   " + String(u["desc"]), 13, Color("ffd9a0"))
			ul.custom_minimum_size.x = 380
			v.add_child(ul)
	return v


## Right-hand tab: hero traits, each weapon's traits (tier and event, with their text) and the
## level-up cards taken.
func _traits_tab(p) -> Control:
	var v := UI.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n_tier := 0
	var n_event := 0
	for wid in p.weapons:
		n_tier += p.weapons[wid].traits.size()
		n_event += p.weapons[wid].event_traits.size()
	v.add_child(UI.label(Loc.t("Traits taken: %d  (event %d)") % [n_tier + n_event, n_event], 14, UI.GOLD))
	for wid in p.weapons:
		var w = p.weapons[wid]
		var wc: Color = WeaponIcon.color_of(wid).lightened(0.35)
		v.add_child(UI.label("%s   %s" % [GameData.WEAPONS[wid]["name"], Loc.t("level %d") % w.level], 17, wc))
		for t in w.traits:
			var def: Dictionary = GameData.find_trait(wid, t)
			v.add_child(_trait_line(def["name"], def["desc"], Color("e8eaf5")))
		for t in w.event_traits:
			var def: Dictionary = GameData.find_event_trait(wid, t)
			v.add_child(_trait_line(def["name"], def["desc"], Color("ffb066")))
		var slots := Loc.t("Event traits: %d / %d") % [w.event_traits.size(), GameData.EVENT_TRAIT_SLOTS]
		v.add_child(UI.label("   " + slots, 12, UI.MUTED))
		if w.traits.is_empty() and w.event_traits.is_empty():
			v.add_child(UI.label("   " + Loc.t("none yet"), 13, UI.MUTED))
	if not p.hero_traits.is_empty():
		v.add_child(UI.label(Loc.t("Hero traits"), 17, Color("b98cf0")))
		for tid in p.hero_traits:
			for t in GameData.HERO_TRAITS.get(p.hero_id, []):
				if t["id"] == tid:
					v.add_child(_trait_line(t["name"], t["desc"], Color("e8eaf5")))
	if not p.generic_taken.is_empty():
		v.add_child(UI.label(Loc.t("Level-up cards"), 17, UI.GOLD))
		for gid in GameData.GENERIC_TRAITS:
			if p.generic_taken.has(gid):
				v.add_child(UI.label("   %s  x%d" % [GameData.GENERIC_TRAITS[gid]["name"], int(p.generic_taken[gid])], 14, Color("e8eaf5")))
	return v


func _trait_line(tname: String, desc: String, col: Color) -> Control:
	var l := UI.wrap_label("%s:  %s" % [tname, desc], 13, col)
	l.custom_minimum_size.x = 380
	l.add_theme_constant_override("line_spacing", 0)
	return l


func _resume() -> void:
	_close_modal()
	get_tree().paused = false


func show_end(victory: bool, reward: int) -> void:
	var v := _open_modal(0.75)
	mode = "end"
	Sfx.play("victory" if victory else "defeat")
	v.add_child(UI.label("VICTORY!" if victory else "DEFEATED", 48, UI.GOLD if victory else (UI.C_MAGENTA if UI.c() else Color("ff6b6b")), HORIZONTAL_ALIGNMENT_CENTER, 5))
	var subtitle := "The horde overwhelmed you."
	if victory:
		subtitle = Loc.t("You vanquished %s and conquered %s.") % [world.boss_def["name"], world.stage["name"]]
	elif world.boss_spawned:
		subtitle = Loc.t("%s claims another soul.") % world.boss_def["name"]
	v.add_child(UI.label(subtitle, 17, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	# First clear of a stage: announce what it unlocked.
	if victory and int(Meta.stages_cleared.get(world.stage_id, 0)) == 1:
		for sid in GameData.STAGE_ORDER:
			if GameData.STAGES[sid]["unlock"] == world.stage_id:
				v.add_child(UI.label(Loc.t("New stage unlocked: %s!") % GameData.STAGES[sid]["name"], 22, GameData.STAGES[sid]["accent"], HORIZONTAL_ALIGNMENT_CENTER, 4))
	for u in Meta.last_unlocks:  # a hero trait earned by a challenge this run
		for t in GameData.HERO_TRAITS.get(u["hero"], []):
			if t["id"] == u["trait"]:
				v.add_child(UI.label(Loc.t("Hero trait unlocked: %s!") % t["name"], 22, Color("b98cf0"), HORIZONTAL_ALIGNMENT_CENTER, 4))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	var rows: Array = [["Time survived", UI.fmt_time(world.time)], ["Enemies defeated", str(world.kills)], ["Level reached", str(world.player.level)], ["Crystals found", str(world.crystals_found)], ["Events cleared", "%d / %d" % [world.events.stats["completed"], world.events.stats["spawned"]]]]
	if world.camps != null:  # Test Lab
		var cs: Dictionary = world.camps.summary()
		rows.append(["Camps cleared", Loc.t("small %d/%d, medium %d/%d, large %d/%d") % [cs["small"][0], cs["small"][1], cs["medium"][0], cs["medium"][1], cs["large"][0], cs["large"][1]]])
	for row in rows:
		grid.add_child(UI.label(row[0], 18, UI.MUTED))
		grid.add_child(UI.label(row[1], 18, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(UI.label(Loc.t("+%d crystals earned") % reward, 28, Color("ff8ee6"), HORIZONTAL_ALIGNMENT_CENTER, 4))
	if not world.tokens_found.is_empty():
		var earned := UI.hbox(18)
		earned.alignment = BoxContainer.ALIGNMENT_CENTER
		for id in world.tokens_found:
			earned.add_child(UI.currency_chip(id, "+" + GameData.currency_text(id, world.tokens_found[id]), 18))
		v.add_child(earned)
	if not world.consumables_used.is_empty():
		var used: PackedStringArray = []
		for id in GameData.CONSUMABLE_ORDER:
			if world.consumables_used.has(id):
				used.append("%s x%d" % [GameData.CONSUMABLES[id]["name"], world.consumables_used[id]])
		v.add_child(UI.label(Loc.t("Consumables used: %s") % ", ".join(used), 15, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var wallet := UI.wallet(15)
	wallet.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(wallet)
	# Victory, death or Abandon Run: back to the pre-run screen, ready for the next run
	var back := UI.button("Back to Start Run", 20, Color("3a6fd8"))
	back.custom_minimum_size.x = 340
	back.pressed.connect(func(): world.main.show_run_setup())
	v.add_child(back)
	# ...or close MRL-Survivors straight away (feedback 2026-12-01)
	var leave := UI.button("Exit to Desktop", 18, Color("555c78"))
	leave.custom_minimum_size.x = 340
	leave.pressed.connect(func(): world.main.show_pc("desktop"))
	Tutorial.tag(leave, "exit_program")  # the tutorial's "back to the desktop" steps point here first
	v.add_child(leave)
	back.call_deferred("grab_focus")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if mode == "":
			show_pause()
		elif mode == "pause":
			_resume()
		elif mode == "pause_stats":
			show_pause()
		elif mode == "trait":
			trait_back.call()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C and not event.ctrl_pressed and not event.shift_pressed and (mode == "" or mode == "sheet"):
		if mode == "sheet":
			_resume()
		elif world.player != null and not world.player.dead:
			show_character()
		get_viewport().set_input_as_handled()
	elif (mode == "level" or mode == "trait" or mode == "reward" or mode == "chest") and event is InputEventKey and event.pressed and not event.echo:
		var idx: int = event.keycode - KEY_1
		var consumables_ok: bool = mode != "trait" and mode != "chest"
		if consumables_ok and event.keycode == KEY_R and not event.shift_pressed and not event.ctrl_pressed:
			if reroll_action != null:
				reroll_action.call()
			get_viewport().set_input_as_handled()
		elif idx >= 0 and idx < 9 and event.shift_pressed and consumables_ok:  # Shift+N: Banish card N
			if idx < card_banish.size() and card_banish[idx] != null:
				card_banish[idx].call()
			get_viewport().set_input_as_handled()
		elif idx >= 0 and idx < 9 and event.ctrl_pressed and consumables_ok:  # Ctrl+N: Echo card N
			if idx < card_echo.size() and card_echo[idx] != null:
				card_echo[idx].call()
			get_viewport().set_input_as_handled()
		elif idx >= 0 and idx < option_actions.size() and not event.shift_pressed and not event.ctrl_pressed:
			option_actions[idx].call()
			get_viewport().set_input_as_handled()
