extends Node
## The playing bot: drives the hero through the real input actions and menus, as a player would.
## Add it next to main (process_mode ALWAYS), set `main`, and it plays whatever run is going.
##
## Every DECIDE_EVERY physics steps it picks a goal (rewards, the running event, a shrine, gems,
## a camp, the nearest fight), turns it into a heading through camp gates and park props, then
## scores 16 headings (and standing still) by how much danger each leads into.

const HazardScript = preload("res://scripts/run/hazard.gd")
const DIRS := 16
const LOOK := 340.0          # px around the hero it reads enemies in
const DECIDE_EVERY := 2
const STEP_T := 0.16         # look-ahead: seconds per step...
const STEPS := 6             # ...and how many of them
const CHASERS := 60          # only the closest matter
const REWARDS := ["cache", "trait_chest", "camp_chest", "event_chest", "chest"]
const CLUMP_GEMS := 8        # it only walks out of its way for a pile of at least this many XP gems...
const CLUMP_XP := 25         # ...or worth this much XP
const CAMP_HP := 0.45        # only takes on camps above this health
const GIVE_UP := 60.0        # seconds without progress before a goal is dropped for a while
const SKIP_FOR := 90.0
# A camp is worth taking on once the hero is this far along: [run seconds, hero level].
const CAMP_READY := {"small": [20.0, 3], "medium": [170.0, 9], "large": [330.0, 16]}
# What each chest source is worth going to (its tier and card odds), against the walk there.
const CHEST_WORTH := {"elite": 1.0, "small": 1.3, "event": 2.0, "medium": 2.6, "large": 3.4}
# Which chest card it takes: relics, then weapon traits, then weapon levels, then hero levels.
const CARD_ORDER := {"relic": 6.0, "trait": 5.0, "new_weapon": 4.5, "weapon": 4.0, "hero": 3.0, "currency": 1.0}
# Hero stats: what each is worth for each weapon carried (offence follows the weapons)...
const GUN := {"might": 2.0, "focus": 1.9, "crit_chance": 1.5, "crit_damage": 1.3, "proj_speed": 0.5, "expanse": 0.6}
const WEAPON_STATS := {
	"pistol": GUN,
	"smg": {"might": 2.3, "focus": 1.8, "crit_chance": 1.4, "crit_damage": 1.1, "proj_speed": 0.5, "expanse": 0.5},
	"shotgun": {"might": 2.3, "focus": 1.8, "crit_chance": 1.4, "crit_damage": 1.2, "proj_speed": 0.5, "expanse": 0.8},
	"rifle": {"might": 1.9, "focus": 1.9, "crit_chance": 1.6, "crit_damage": 1.5, "proj_speed": 0.7, "expanse": 0.5},
	"launcher": {"demolition": 2.3, "expanse": 2.2, "focus": 1.7, "might": 1.3, "crit_chance": 1.0, "crit_damage": 0.9},
	"grenade": {"demolition": 2.2, "expanse": 2.1, "focus": 1.7, "might": 1.2, "crit_chance": 0.9, "crit_damage": 0.8},
	"greataxe": {"might": 1.9, "expanse": 1.9, "focus": 1.6, "demolition": 1.2, "crit_chance": 1.2, "crit_damage": 1.1},
	"rapier": {"focus": 2.0, "might": 1.9, "crit_chance": 1.5, "expanse": 1.4, "crit_damage": 1.3},
	"riot_shield": {"expanse": 1.8, "might": 1.6, "focus": 1.5, "crit_chance": 1.0, "crit_damage": 0.9},
}
# ...and what the rest are worth whatever is carried.
const STAT_WORTH := {"toughness": 1.3, "bulwark": 1.3, "fleet": 1.2, "wellspring": 1.1, "vigor": 0.9, "remedy": 0.7,
	"attraction": 1.0, "insight": 1.2}
const DOT_WORTH := {"agony": 1.8, "virulence": 1.5}  # (only offered once a weapon burns, poisons or bleeds)
const RARITY := [1.0, 1.8, 2.8, 4.5]  # a rarer card is simply more stat

var main
var camps_first := 1.0   # multiplies what a camp's chest is worth going to (0 = ignores camps)
var camp_level := 1.0    # multiplies the levels in CAMP_READY
var camp_reach := 9000.0 # how far it will go for a chest source
var start_hp := 0.6   # health it wants before starting an event
var start_level := 8.0
# How it plays (balance_sim can override them by name, to compare).
var room := 90.0      # px of space it wants from an enemy, on top of the enemy's size
var out_w := 0.22     # how hard it avoids headings full of enemies
var circle_w := 0.0    # how much it runs round the horde (helped in neither try)
var pull_w := 1.0     # how strongly goals draw it
var finish_hold := 175.0  # how close it gets to a camp's last few guards (its guns shoot what is nearest)
var menu_delay := 0.0  # seconds a menu stays up before it picks (the watched Bot Run)
var _menu_wait := 0.0
var line := -1        # trait line for every weapon (0-2); -1 = a random one per weapon per run
var lines := {}       # weapon id -> the trait line it sticks to this run
var _trait_weapon := ""
var _beacon := 0
var active := true
var step := 0
var dir := Vector2.RIGHT
var dodge_held := false

# What the run looked like (read by the runner).
var min_hp := 1.0
var hp_lost := {}            # minute -> health lost, as a share of max
var goals := {}              # goal kind -> seconds spent on it
var picks: Array = []        # "m:ss what was picked"
var events_seen := {}        # site -> [name, last state]
var dodges := 0
var levels := {}            # minute -> hero level as it began
var _last_hp := -1.0
var _goal_key = null
var _goal_t := 0.0
var _goal_best := INF
var _skip := {}              # goal key -> run time until which it is ignored


func reset() -> void:
	step = 0
	dir = Vector2.RIGHT
	min_hp = 1.0
	hp_lost = {}
	goals = {}
	picks = []
	events_seen = {}
	dodges = 0
	levels = {}
	_last_hp = -1.0
	_goal_key = null
	_skip = {}
	lines = {}
	_beacon = 0
	_menu_wait = 0.0
	release()


func release() -> void:
	for a in ["move_right", "move_left", "move_down", "move_up", "dodge"]:
		Input.action_release(a)
	dodge_held = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -100  # steer before the hero moves


func _physics_process(_delta: float) -> void:
	if not active or main == null:
		return
	var w = main.current
	if w == null or not "player" in w or w.player == null or not w.running:
		return
	_menus(w, _delta)
	if w.hud.mode != "" or get_tree().paused:
		return
	var p = w.player
	var frac: float = p.hp / maxf(1.0, p.max_hp)
	min_hp = minf(min_hp, frac)
	if not levels.has(int(w.time / 60.0)):
		levels[int(w.time / 60.0)] = p.level
	if _last_hp >= 0.0 and frac < _last_hp:
		var m := int(w.time / 60.0)
		hp_lost[m] = float(hp_lost.get(m, 0.0)) + _last_hp - frac
	_last_hp = frac
	step += 1
	if dodge_held:
		Input.action_release("dodge")
		dodge_held = false
	if step % DECIDE_EVERY == 0:
		_watch_events(w)
		_steer(w)


# --- Menus --------------------------------------------------------------------------------

func _menus(w, delta: float) -> void:
	var mode: String = w.hud.mode
	if mode == "" or w.hud.option_actions.is_empty():
		_menu_wait = 0.0
		return
	_menu_wait += delta
	if _menu_wait < menu_delay:
		return
	_menu_wait = 0.0
	var pick := 0
	var what := ""
	if mode == "level":
		var best := -INF
		for i in w.offer.size():
			var s := _card_score(w, w.offer[i])
			if s > best:
				best = s
				pick = i
		if pick < w.offer.size():
			var o: Dictionary = w.offer[pick]
			if o.get("kind", "") == "trait":
				_trait_weapon = String(o["id"])
			else:
				what = "%s %s" % [o.get("kind", ""), o.get("id", "")]
				if o.get("kind", "") == "generic":
					what += " " + GameData.GENERIC_TIER_NAMES[int(o["tier"])]
	elif mode == "trait":  # the weapon's three traits: always the same line
		var weapon = w.player.weapons.get(_trait_weapon)
		if weapon != null:
			if not lines.has(_trait_weapon):
				lines[_trait_weapon] = line if line >= 0 else randi() % 3
			var choices: Array = GameData.tier_choices(_trait_weapon, weapon.traits.size())
			pick = int(lines[_trait_weapon]) % maxi(1, choices.size())
			what = "trait %s line%d %s" % [_trait_weapon, pick + 1, choices[pick]["id"]]
	elif mode == "reward":  # a relic: for the weapon it has put the most into
		var options: Array = w.pending_rewards[0]["options"]
		var best := -INF
		for i in options.size():
			var s := _weapon_weight(w, options[i]["weapon"])
			if s > best:
				best = s
				pick = i
		what = "relic %s" % options[pick]["trait"]["id"]
	elif mode == "chest" and String(w.chest_view.get("stage", "")) == "cards":
		var rows: Array = w.chest_view["rows"]
		var best := -INF
		for i in rows.size():
			var s := float(CARD_ORDER.get(rows[i].get("cat", ""), 0.0))
			if rows[i].get("random", false):  # a random card of a kind is the bigger one (not for relics: no choice)
				s += -0.1 if rows[i]["cat"] == "relic" else 0.2
			if s > best:
				best = s
				pick = i
		what = "chest %s from %s" % [rows[pick].get("cat", ""), w.chest_view["source"]]
	pick = mini(pick, w.hud.option_actions.size() - 1)
	if what != "":
		picks.append("%d:%02d %s" % [int(w.time) / 60, int(w.time) % 60, what])
	w.hud.option_actions[pick].call()


## How much the run leans on a weapon: its level and traits.
func _weapon_weight(w, id: String) -> float:
	var weapon = w.player.weapons.get(id)
	return 0.0 if weapon == null else float(weapon.level) + 1.5 * float(weapon.traits.size())


## A hero stat's worth to the weapons carried, weighted by how much the run leans on each.
func _stat_worth(w, stat: String) -> float:
	if DOT_WORTH.has(stat):
		return DOT_WORTH[stat]
	if STAT_WORTH.has(stat):
		return STAT_WORTH[stat]
	var sum := 0.0
	var total := 0.0
	for id in w.player.weapons:
		var k := _weapon_weight(w, id)
		sum += k * float(WEAPON_STATS.get(id, GUN).get(stat, 0.3))
		total += k
	return sum / maxf(total, 0.001)


func _card_score(w, o: Dictionary) -> float:
	match String(o.get("kind", "")):
		"trait":  # which weapon gets the next trait of its line
			return 20.0 + _weapon_weight(w, o["id"])
		"weapon":
			if int(o.get("level", 1)) > 1:
				return 10.0 + _weapon_weight(w, o.get("id", ""))
			return 9.0 if w.player.weapons.size() < 3 else 1.5
		"generic":
			return _stat_worth(w, String(o.get("id", ""))) * float(RARITY[int(o.get("tier", 0))])
	return 0.0


# --- Goals --------------------------------------------------------------------------------

## The distance it likes to fight from: close with only melee weapons.
func _range(w) -> float:
	for id in w.player.weapons:
		if bool(GameData.WEAPONS.get(id, {}).get("projectile", false)):
			return 175.0
	return 85.0


func _skipped(w, key) -> bool:
	return float(_skip.get(key, -1.0)) > w.time


## {"key", "pos", "hold" (stay within this of pos; 0 = go right there), "site"} for what to do now.
func _goal(w, pos: Vector2, hp: float) -> Dictionary:
	var best = null
	var best_d := INF
	for k in w.pickups:
		if not is_instance_valid(k) or _skipped(w, k):
			continue
		var d: float = pos.distance_to(k.position)
		if (k.kind in REWARDS and d < 3000.0) or (k.kind == "heal" and hp < 0.6 and d < 700.0):
			if d < best_d:
				best_d = d
				best = k
	if best != null:
		return {"kind": "reward", "key": best, "pos": best.position}
	if w.boss != null and is_instance_valid(w.boss) and not w.boss.dead:
		return {"kind": "boss", "key": "boss", "pos": w.boss.position, "hold": _range(w)}

	var sites: Array = w.events.sites
	for s in sites:
		if s.state == "active" and not _skipped(w, s):
			return _event_goal(w, s, pos)
	var shrine = _nearest_shrine(w, pos, 500.0)  # on the way: take it
	if shrine != null:
		return {"kind": "shrine", "key": shrine, "pos": shrine.position}
	var chest := _chest_goal(w, pos, hp)
	if not chest.is_empty():
		return chest
	shrine = _nearest_shrine(w, pos, 1600.0)
	if shrine != null:
		return {"kind": "shrine", "key": shrine, "pos": shrine.position}
	var clump = _gem_clump(w, pos, 700.0)
	if clump != null:
		return {"kind": "gems", "key": clump, "pos": clump.position}
	var camp = _nearest_camp(w, pos)  # nothing better: make for a camp, ready or not
	if camp != null:
		return {"kind": "to_camp", "key": camp, "pos": camp.position}

	var foe = null
	best_d = 1200.0
	for e in w.query_enemies(pos, 1200.0):
		var d: float = pos.distance_to(e.position)
		if not e.is_prop and d < best_d:
			best_d = d
			foe = e
	if foe != null:
		return {"kind": "fight", "key": "fight", "pos": foe.position, "hold": _range(w)}
	return {}


func _nearest_shrine(w, pos: Vector2, reach: float):
	var best = null
	for s in w.shrines:
		var d: float = pos.distance_to(s.position)
		if not s.used and d < reach and not _skipped(w, s):
			reach = d
			best = s
	return best


## The best large pile of XP gems within `reach` (single gems are picked up only in passing), or null.
func _gem_clump(w, pos: Vector2, reach: float):
	var gems: Array = w.pickups.filter(func(k): return is_instance_valid(k) and k.kind == "xp" and pos.distance_to(k.position) < reach and not _skipped(w, k))
	var best = null
	var best_k := 0.0
	for k in gems:
		var count := 0
		var xp := 0.0
		for o in gems:
			if o.position.distance_squared_to(k.position) < 110.0 * 110.0:
				count += 1
				xp += float(o.value)
		if count < CLUMP_GEMS and xp < CLUMP_XP:
			continue
		var worth: float = xp / (120.0 + pos.distance_to(k.position))
		if worth > best_k:
			best_k = worth
			best = k
	return best


func _nearest_camp(w, pos: Vector2):
	var best = null
	if w.camps != null and camps_first > 0.0:
		var d := INF
		for c in w.camps.camps:
			if not c.is_cleared() and c.size_id == "small" and not _skipped(w, c) and pos.distance_to(c.position) < d:
				d = pos.distance_to(c.position)
				best = c
	return best


## The most worthwhile chest source for the walk there (an elite, a camp it is ready for, an
## event), or {}. The one it is already after counts for more, so it doesn't dither.
func _chest_goal(w, pos: Vector2, hp: float) -> Dictionary:
	var found := {"score": 0.0, "goal": {}}
	var offer := func(worth: float, d: float, goal: Dictionary) -> void:
		if d > camp_reach or _skipped(w, goal["key"]):
			return
		var sc := worth / (500.0 + d)
		if typeof(_goal_key) == typeof(goal["key"]) and _goal_key == goal["key"]:
			sc *= 1.35
		if sc > found["score"]:
			found["score"] = sc
			found["goal"] = goal
	if hp > CAMP_HP:
		for e in w.query_enemies(pos, 450.0):  # only one close by: its guns shoot whatever is nearest
			if e.elite and not e.dead and e != w.boss and e.event_owner == null and not "warchief" in e and not e.has_meta("sec"):
				offer.call(CHEST_WORTH["elite"], pos.distance_to(e.position),
					{"kind": "elite", "key": e, "pos": e.position, "hold": 110.0, "progress": e.hp})
	if hp > start_hp and w.player.level >= int(start_level):
		for s in w.events.sites:
			if s.state == "idle":
				offer.call(CHEST_WORTH["event"], pos.distance_to(s.position), {"kind": "to_event", "key": s, "pos": s.points()[0]})
	if w.camps != null and hp > CAMP_HP and camps_first > 0.0:
		for c in w.camps.camps:
			var ready: Array = CAMP_READY[c.size_id]
			if c.is_cleared() or w.time < ready[0] or w.player.level < ready[1] * camp_level:
				continue
			offer.call(float(CHEST_WORTH[c.size_id]) * camps_first, pos.distance_to(c.position), _camp_goal(w, c, pos))
	return found["goal"]


## Clearing camp `c`: its guards one at a time, closing in until nothing is in the way of a shot.
func _camp_goal(w, c, pos: Vector2) -> Dictionary:
	var target: Vector2 = c.position
	var near := INF
	for g in c.guards:
		if is_instance_valid(g) and not g.dead and pos.distance_to(g.position) < near:
			near = pos.distance_to(g.position)
			target = g.position
	var clear: bool = near < INF and (w.obstacles == null or w.obstacles.first_block(pos, target) == null)
	return {"kind": "camp", "key": c, "pos": target, "hold": (minf(finish_hold, _range(w)) if c.guards.size() + c.roster.size() <= 3 else _range(w)) if clear else 0.0,
		"progress": float(c.guards.size() + c.roster.size()) * 1000.0}


func _event_goal(w, s, pos: Vector2) -> Dictionary:
	var out := {"kind": "event", "key": s, "site": s, "pos": s.position, "progress": -float(s.progress)}
	match String(s.type_id):
		"beacon":
			if s.variant == "two":  # the emptier beacon that isn't locked full
				if s.lit[_beacon] and not s.lit[1 - _beacon]:  # stay until it is full, then the other
					_beacon = 1 - _beacon
				out["pos"] = s.position + s.beacon_rel[_beacon]
			out["hold"] = s.radius * 0.6
			out["inside"] = [out["pos"], s.radius * 0.9]
		"ritual":
			out["hold"] = s.radius * 0.55
			out["inside"] = [s.position, s.radius * 0.95]
			var near := INF
			for e in w.query_enemies(s.position, s.radius + 700.0):
				if e.marked and e.event_owner == s and pos.distance_to(e.position) < near:
					near = pos.distance_to(e.position)
					out["pos"] = e.position
					out["hold"] = _range(w)
		_:  # champions and nests: go and kill them
			var near := INF
			for e in s.members:
				if is_instance_valid(e) and not e.dead and pos.distance_to(e.position) < near:
					near = pos.distance_to(e.position)
					out["pos"] = e.position
					out["hold"] = _range(w)
	return out


## Drops a goal that isn't getting anywhere.
func _check_progress(w, goal: Dictionary, pos: Vector2) -> void:
	var key = goal.get("key")
	if typeof(key) == TYPE_STRING:
		return
	var measure: float = goal.get("progress", 0.0)
	if goal["kind"] in ["reward", "shrine", "gems", "to_event", "to_camp"]:
		measure = pos.distance_to(goal["pos"])
	elif goal["kind"] in ["camp", "elite"]:
		measure += minf(pos.distance_to(goal["pos"]), 999.0)
	if typeof(_goal_key) != typeof(key) or _goal_key != key:
		_goal_key = key
		_goal_best = measure
		_goal_t = w.time
	elif measure < _goal_best - 8.0:
		_goal_best = measure
		_goal_t = w.time
	elif w.time - _goal_t > (20.0 if goal["kind"] == "elite" else GIVE_UP) and goal["kind"] != "event":
		_skip[key] = w.time + SKIP_FOR
		_goal_key = null


func _watch_events(w) -> void:
	for s in w.events.sites:
		if not events_seen.has(s):
			events_seen[s] = [s.title(), s.state]
		events_seen[s][1] = s.state if not s.state in ["", "gone"] else events_seen[s][1]


## ["Blood Ritual: Pulse done", ...] for every event that was at least started.
func event_results() -> Array:
	var out: Array = []
	for v in events_seen.values():
		if v[1] in ["active", "done", "failed"]:
			out.append("%s: %s" % [v[0], v[1]])
	return out


# --- Moving -------------------------------------------------------------------------------

func _steer(w) -> void:
	var p = w.player
	var pos: Vector2 = p.position
	var hp: float = p.hp / maxf(1.0, p.max_hp)
	var speed: float = float(p.stats["speed"])
	var reach := _range(w)
	var goal := _goal(w, pos, hp)
	if not goal.is_empty():
		_check_progress(w, goal, pos)
		goals[goal["kind"]] = float(goals.get(goal["kind"], 0.0)) + DECIDE_EVERY / 60.0

	# The heading the goal asks for, and how much it matters.
	var want := Vector2.ZERO
	var pull := 0.0
	if not goal.is_empty():
		var target: Vector2 = goal["pos"]
		var d := pos.distance_to(target)
		var hold: float = goal.get("hold", 0.0)
		if d > hold + 10.0:
			var way := target
			if w.camps != null:
				way = w.camps.steer(pos, way)
			if w.park != null:
				way = w.park.around(pos, way, p.radius)
			want = (way - pos).normalized()
			pull = 0.55 if goal["kind"] in ["reward", "event", "shrine", "to_event", "to_camp", "camp", "elite"] else 0.4
		elif hold > 0.0:  # in range: circle it
			want = (target - pos).normalized().orthogonal()
			pull = 0.2
			if d < hold * 0.6:
				want = (want - (target - pos).normalized()).normalized()

	var near: Array = []
	for e in w.query_enemies(pos, LOOK):
		if not e.dead and not e.is_prop and pos.distance_squared_to(e.position) < LOOK * LOOK:
			near.append(e)
	if w.boss != null and is_instance_valid(w.boss) and not w.boss.dead and not w.boss in near:
		near.append(w.boss)
	var shots: Array = []
	for b in w.enemy_bullets:
		if is_instance_valid(b) and pos.distance_squared_to(b.position) < 300.0 * 300.0:
			shots.append(b)
	var hazards: Array = []
	for h in w.pickup_layer.get_children():
		if h.get_script() == HazardScript and pos.distance_squared_to(h.position) < pow(h.radius + 260.0, 2):
			if (not h.struck and h.damage > 0.0) or h.dps > 0.0:
				hazards.append(h)

	var fear := 1.0 + (1.0 - hp) * 1.6
	if near.size() > CHASERS:
		near.sort_custom(func(a, b): return pos.distance_squared_to(a.position) < pos.distance_squared_to(b.position))
		near.resize(CHASERS)
	# How pressed it is right now: the goal matters less the closer the horde.
	var press := 0.0
	var horde := Vector2.ZERO  # where the nearby enemies are, on average (as a pull direction)
	for e in near:
		var gap: float = maxf(1.0, pos.distance_to(e.position) - float(e.radius))
		if gap < 120.0:
			press += 1.0 - gap / 120.0
		horde += (e.position - pos).normalized() * (1.0 - minf(gap, LOOK) / LOOK)
	pull /= 1.0 + press * 0.5
	# Kiting: run round the horde's edge, always the same way, and it strings out behind.
	var circle := horde.normalized().orthogonal() if near.size() > 3 else Vector2.ZERO
	var best_dir := Vector2.ZERO
	var best := INF
	for i in DIRS:  # always moving: standing still dodges the penalties and gets it surrounded
		var d := Vector2.from_angle(TAU * i / DIRS)
		var score := 0.0
		score = _walk(w, p, d, speed, near, shots, hazards)
		score *= fear
		score -= pull * pull_w * d.dot(want)
		score -= minf(press, 2.0) * circle_w * d.dot(circle)
		# The way out: headings with many enemies down them (near ones count most) are bad.
		var down := 0.0
		var total := 0.0
		for e in near:
			var to: Vector2 = e.position - pos
			var len := maxf(1.0, to.length())
			var facing := d.dot(to / len)
			total += maxf(0.0, 1.0 - len / 320.0)
			if facing > 0.6 and len < 320.0:
				down += (facing - 0.6) * 2.5 * (1.0 - len / 320.0)
		# As a share of what is around, so a big crowd can't outweigh walls and hits.
		score += down / maxf(total, 1.0) * minf(total, 4.0) * out_w * 4.0 * fear
		# A wall a little way off is a dead end.
		var ahead: Vector2 = pos + d * 110.0
		if (w.obstacles != null and (w.obstacles.blocked(ahead, p.radius) or w.obstacles.first_block(pos, ahead) != null)) or (w.park != null and w.park.blocked(ahead, p.radius)):
			score += 0.3 * fear * minf(press + 0.5, 2.0)
		if goal.has("inside"):
			var c: Vector2 = goal["inside"][0]
			var out: float = (pos + d * speed * 0.3).distance_to(c) - float(goal["inside"][1])
			if out > 0.0:
				score += 0.3 + out / 200.0
		score -= 0.1 * d.dot(dir)
		if score < best:
			best = score
			best_dir = d
	# Hemmed in: leave by the thinnest side, dodging through whatever is there.
	var close := near.filter(func(e): return pos.distance_to(e.position) < float(e.radius) + float(p.radius) + 34.0)
	if close.size() >= 3 and p.dodge_cd <= 0.0:
		var thin := INF
		for i in DIRS:
			var d := Vector2.from_angle(TAU * i / DIRS)
			var land: Vector2 = pos + d * float(p.stats["dodge_dist"])
			var k := 0.0
			for e in near:
				k += 1.0 / maxf(25.0, land.distance_to(e.position))
			if w.obstacles != null and (w.obstacles.blocked(land, p.radius) or w.obstacles.first_block(pos, land) != null):
				k += 10.0
			if k < thin:
				thin = k
				best_dir = d
		dir = best_dir
		_press(dir)
		Input.action_press("dodge")
		dodge_held = true
		dodges += 1
		return
	dir = best_dir
	_press(dir)

	# Dodge what is about to land.
	var threat := false
	for e in near:
		if pos.distance_to(e.position) < float(e.radius) + float(p.radius) + 8.0 + float(e.speed) * 0.12:
			threat = true
	for b in shots:
		if pos.distance_to(b.position + b.velocity * 0.1) < 26.0:
			threat = true
	for h in hazards:
		if not h.struck and h.delay - h.t < 0.25 and pos.distance_to(h.position) < h.radius + 8.0:
			threat = true
	if threat and p.dodge_cd <= 0.0 and reach > 0.0:
		Input.action_press("dodge")
		dodge_held = true
		dodges += 1


## How much harm heading `d` leads into: the hero walks it while everything nearby chases, shots
## fly on and marked strikes land. Sooner harm counts for more.
func _walk(w, p, d: Vector2, speed: float, near: Array, shots: Array, hazards: Array) -> float:
	var q: Vector2 = p.position
	var at: Array = near.map(func(e): return e.position)
	var harm := 0.0
	var weight := 1.0
	var safe: float = p.invuln  # the hero can't be hurt again for this long: a crowd hurts like one
	for k in STEPS:
		var t := STEP_T * (k + 1)
		var moved: Vector2 = q + d * speed * STEP_T
		if w.obstacles != null:  # in short steps, or a long one jumps a fence
			moved = w.obstacles.move(q, d * speed * STEP_T, p.radius)
		if w.park != null:
			moved = w.park.resolve(moved, p.radius)
		if d != Vector2.ZERO and moved.distance_to(q) < speed * STEP_T * 0.5:
			harm += 1.2 * weight  # pressing into something: going nowhere, the worst place to be
		q = moved
		var bite := 0.0  # the worst thing touching this step
		var crowd := 0
		for i in near.size():
			var e = near[i]
			var ep: Vector2 = at[i]
			var to := q - ep
			var len := to.length()
			var reach: float = float(e.radius) + float(p.radius)
			ep += to / maxf(len, 1.0) * minf(len, float(e.speed) * STEP_T)
			if e.ab_state == "dash" or (e.ab_state == "windup" and e.ab.get("kind", "") == "dash" and e != w.boss):
				var end: Vector2 = e.position + e.ab_dir * float(e.ab.get("speed", 400.0)) * float(e.ab.get("time", 0.5))
				if q.distance_to(Geometry2D.get_closest_point_to_segment(q, e.position, end)) < reach + 16.0:
					harm += 0.7 * weight
			at[i] = ep
			var gap := q.distance_to(ep) - reach
			var worth: float = (1.0 + float(e.damage) * 0.1) * (2.5 if e == w.boss else 1.0)
			if gap < 4.0:
				bite = maxf(bite, worth)
				crowd += 1
			elif gap < room:
				var near_k := 1.0 - gap / room
				harm += near_k * near_k * 0.12 * worth * weight
		safe -= STEP_T
		if bite > 0.0:
			harm += 0.05 * mini(crowd, 8) * weight  # (bodies still pin it in)
			if safe <= 0.0:
				harm += 1.3 * bite * weight
				safe = p.HIT_INVULN
		for b in shots:
			# the whole stretch it flies this step, so fast shots aren't stepped over
			var a: Vector2 = b.position + b.velocity * (t - STEP_T)
			var g: float = q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b.position + b.velocity * t))
			if g < p.radius + 14.0:
				harm += 1.4 * weight
		for h in hazards:
			if (h.struck or h.delay - h.t < t + 0.2) and q.distance_to(h.position) < h.radius + p.radius:
				harm += 0.8 * weight
		weight *= 0.82
	return harm


func _press(d: Vector2) -> void:
	for a in [["move_right", d.x], ["move_left", -d.x], ["move_down", d.y], ["move_up", -d.y]]:
		if a[1] > 0.05:
			Input.action_press(a[0], minf(1.0, a[1]))
		else:
			Input.action_release(a[0])
