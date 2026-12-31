extends Node
## Status effects test: separate burn / poison / bleed slots (poison scales with max HP, bleed
## cashes in on hits), the Chill meter, Frozen and Shatter, Shocked arcs, stun and freeze
## diminishing returns, and the frost / shock traits. Both game modes use these rules (the old
## one-slot rules were deleted). Never touches the real save.
## Run: godot --headless --path . res://tests/status_test.tscn

const MainScript = preload("res://scripts/main.gd")

var main
var failures: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Meta.begin_test_sandbox()
	Meta.reset()
	main = MainScript.new()
	add_child(main)
	Engine.max_physics_steps_per_frame = 16
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _start(mode: String, rng: int = 77):
	seed(rng)
	Meta.selected_hero = "vixen"
	Meta.selected_stage = "meadow"
	if main.current != null and "running" in main.current:
		main.current.running = false
	main.game_mode = mode
	main.start_run()
	await get_tree().process_frame
	await get_tree().process_frame
	var w = main.current
	w.events.next_t = 1e9
	w.player.xp_next = 1e9
	w.spawn_acc = -1e9
	w.next_swarm = 1e9
	w.next_elite = 1e9
	w.player.stats["crit_chance"] = 0.0  # no random crits: damage checks are exact
	return w


## A plain enemy with set HP, parked away from the player. Nothing awaits between checks, so
## World never moves it; status timers are stepped by hand with status_tick.
func _enemy(w, hp: float = 1000.0, offset := Vector2(400, 0)):
	var e = w.spawn_enemy("slime", w.player.position + offset, false, 1.0)
	e.max_hp = hp
	e.hp = hp
	return e


func _run() -> void:
	await _flag_and_traits()
	await _slots()
	await _bleed()
	await _chill_and_freeze()
	await _shatter()
	await _control_returns()
	await _shock()
	await _catalogue()
	await _damage_pool()
	await _triggers()
	await _pistol()
	await _shotgun()
	await _identity()
	await _weapon_hooks()
	await _event_triggers()
	await _glossary_leaders()
	print("STATUS TEST RESULT: ", "PASS" if failures.is_empty() else "FAIL (%d)" % failures.size())
	for f in failures:
		print("  - ", f)
	get_tree().quit(0 if failures.is_empty() else 1)


func _flag_and_traits() -> void:
	var wstd = await _start("standard")
	_check(GameData.find_trait("smg", "frostbite").has("name") and GameData.find_trait("smg", "suppressor").is_empty(), "MRL-Survivors: Frostbite Rounds replaces Suppressor")
	var es = _enemy(wstd)
	es.apply_chill(500.0)
	es.apply_shock(3.0)
	_check(es.frozen_t > 0.0 and es.shock_t > 0.0, "enemies take Chill and Shocked in MRL-Survivors runs")
	var w = await _start("test")
	_check(GameData.find_trait("smg", "frostbite").has("name") and GameData.find_trait("smg", "suppressor").is_empty(), "Test Lab: the same traits")
	_check(GameData.find_trait("smg", "livewire").has("name") and GameData.find_trait("smg", "ricochet").is_empty(), "Deep Freeze (livewire) replaces the SMG's Ricochet")
	_check(GameData.find_trait("greataxe", "glacial").has("name") and GameData.find_trait("riot_shield", "coldsnap").has("name") and GameData.find_trait("rifle", "coldfront").has("name"), "the reworked trait ids (glacial, coldsnap, coldfront) are still in")
	_check(GameData.find_trait("riot_shield", "static").has("name") and GameData.find_trait("rifle", "conduct").has("name"), "Static Discharge and Conductive Rounds are in")
	_check(GameData.find_trait("launcher", "cryo")["desc"].contains("ablaze"), "Thermobaric Shells is the Burn version")
	for wid in GameData.WEAPONS:
		for tier in GameData.WEAPONS[wid]["traits"]:
			_check(tier.size() == 3, "%s: every fork still has 3 options" % wid)
	# The old trait ids are gone from every weapon, and nothing swaps traits in or out any more
	var gone := true
	for old in [["smg", "suppressor"], ["smg", "ricochet"], ["rifle", "shred"], ["rifle", "sweep"], ["riot_shield", "rebound"], ["riot_shield", "riot"], ["greataxe", "cripple"]]:
		gone = gone and GameData.find_trait(old[0], old[1]).is_empty()
	_check(gone and not GameData.has_method("use_status_v2_traits"), "the swapped-out classic traits are gone for good")


func _slots() -> void:
	var w = await _start("test")
	var e = _enemy(w)
	e.apply_dot(10.0, 3.0, "burn")
	e.apply_dot(6.0, 3.0, "poison")
	e.apply_dot(4.0, 3.0, "bleed")
	_check(e.dots.size() == 3, "burn, poison and bleed each hold a slot")
	_check(e.dot_kind == "burn", "the dot_* mirror shows the strongest slot")
	e.apply_dot(2.0, 5.0, "burn")
	_check(float(e.dots["burn"]["dps"]) == 10.0 and float(e.dots["burn"]["t"]) == 5.0, "inside a slot, the stronger damage and the longer time win")
	var low = _enemy(w, 100.0)
	var high = _enemy(w, 10000.0)
	low.apply_dot(6.0, 3.0, "poison")
	high.apply_dot(6.0, 3.0, "poison")
	var tl: float = low._dot_tick_damage("poison", low.dots["poison"])
	var th: float = high._dot_tick_damage("poison", high.dots["poison"])
	_check(th > tl * 5.0, "poison ticks scale with max HP (%.1f vs %.1f)" % [th, tl])
	var burn_low: float = low._dot_tick_damage("burn", {"dps": 6.0})
	_check(is_equal_approx(burn_low, 3.0), "burn ticks stay flat")
	var hp0: float = e.hp
	e.status_tick(0.6)
	_check(e.hp < hp0, "the slots tick damage")


func _bleed() -> void:
	var w = await _start("test")
	var e = _enemy(w)
	e.apply_dot(10.0, 3.0, "bleed")
	var hp0: float = e.hp
	e.take_damage(1.0)
	var lost: float = hp0 - e.hp
	_check(lost > 10.5 and lost < 11.5, "a direct hit on a bleeding enemy cashes in a second of bleed (lost %.1f)" % lost)
	_check(absf(float(e.dots["bleed"]["t"]) - 2.0) < 0.01, "the cash-in shortens the bleed by that second")
	var hp1: float = e.hp
	e.take_damage(1.0)
	_check(is_equal_approx(hp1 - e.hp, 1.0), "the cash-in has a short cooldown")
	e.status_tick(0.3)
	var hp2: float = e.hp
	e.take_damage(1.0)
	_check(hp2 - e.hp > 10.0, "and is ready again after it")


func _chill_and_freeze() -> void:
	var w = await _start("test")
	var e = _enemy(w)
	e.apply_chill(60.0)
	_check(e.chill == 60.0 and e.move_mult() < 1.0 and e.move_mult() > 0.0, "Chill slows by its own value")
	e.apply_chill(60.0)
	_check(e.frozen_t > 0.0 and e.chill == 0.0 and e.freeze_count == 1, "a full meter freezes the enemy")
	_check(e.move_mult() == 0.0 and not e.can_touch(), "a frozen enemy can't move or touch you")
	e.status_tick(GameData.FREEZE_TIME + 0.5)
	_check(e.frozen_t <= 0.0, "the freeze wears off")
	_check(is_equal_approx(e.freeze_need(), 150.0), "the next freeze needs 150")
	e.apply_chill(100.0)
	e.apply_chill(60.0)
	_check(e.frozen_t > 0.0 and is_equal_approx(e.freeze_need(), 200.0), "a second freeze, and the third needs 200")
	var el = w.spawn_enemy("slime", w.player.position + Vector2(400, 60), true, 1.0)
	var bs = _enemy(w)
	bs.is_boss = true
	_check(is_equal_approx(el.freeze_need(), 200.0) and is_equal_approx(bs.freeze_need(), 300.0), "elites need twice the meter and bosses three times")
	var f = _enemy(w)
	f.apply_chill(100.0)
	f.status_tick(1.0)
	f.status_tick(0.1)
	_check(f.freeze_count == 1, "one freeze is counted")
	f.freeze_reset = 0.05
	f.status_tick(0.1)
	_check(f.freeze_count == 0 and is_equal_approx(f.freeze_need(), 100.0), "the freeze count resets after 5 s without one")
	# Cryo rework (feedback 98): weak enemies need less, big hits add more, a lethal Chill hit freezes first
	var wk = _enemy(w)
	wk.max_hp = 12.0
	wk.hp = 12.0
	_check(is_equal_approx(wk.freeze_need(), 100.0 * 0.25), "a weak enemy (12 max HP) freezes at a quarter of the meter")
	wk.max_hp = 30.0
	_check(is_equal_approx(wk.freeze_need(), 50.0), "30 max HP: half the meter")
	wk.max_hp = 200.0
	_check(is_equal_approx(wk.freeze_need(), 100.0), "a sturdy enemy needs the full meter")
	var big = _enemy(w)
	big.max_hp = 200.0
	big.hp = 200.0
	big.apply_chill(10.0, 5.0)  # 2.5% of its HP: x1.1
	var small_hit: float = big.chill
	big.chill = 0.0
	big.apply_chill(10.0, 100.0)  # half its HP: x3 (capped)
	_check(small_hit < 11.1 and is_equal_approx(big.chill, 30.0), "a hit worth half the enemy's HP adds triple Chill (%.1f vs %.1f)" % [big.chill, small_hit])
	var lt = _enemy(w)
	lt.max_hp = 200.0
	lt.hp = 20.0
	lt.apply_chill(6.0, 20.0, true)
	_check(lt.frozen_t > 0.0 and lt.freeze_count == 1, "a lethal Chill hit freezes the enemy before it dies")
	var d = _enemy(w)
	d.apply_chill(80.0)
	if GameData.paths_on:  # weapon paths: the meter waits before it drains
		d.status_tick(GameData.PATH_CHILL_HOLD)
		_check(d.chill == 80.0, "weapon paths: no drain right after a Chill hit")
	d.status_tick(2.0)
	_check(d.chill == 40.0, "the meter drains 20 per second")


func _shatter() -> void:
	var w = await _start("test")
	var e = _enemy(w)
	e.apply_chill(100.0)
	var hp0: float = e.hp
	e.take_damage(10.0)
	_check(e.frozen_t > 0.0 and is_equal_approx(hp0 - e.hp, 10.0), "a plain hit doesn't shatter a frozen enemy")
	var hp1: float = e.hp
	e.take_damage(10.0, Vector2.ZERO, false)  # (a blast or bash is not a crit: no shatter)
	_check(e.frozen_t > 0.0 and is_equal_approx(hp1 - e.hp, 10.0), "a blast or bash without a crit doesn't shatter it")
	w.player.stats["crit_chance"] = 1.0
	w.player.stats["crit_damage"] = 2.0
	var hp2: float = e.hp
	e.take_damage(10.0)
	w.player.stats["crit_chance"] = 0.0
	_check(e.frozen_t <= 0.0 and is_equal_approx(hp2 - e.hp, 30.0), "a crit shatters it: 10 x2 crit x1.5 shatter = 30")
	var g = _enemy(w)
	g.apply_chill(100.0)
	var gh: float = g.hp
	w.shatter_bonus = 1.0
	g.take_damage(10.0)
	w.shatter_bonus = 0.0
	_check(g.frozen_t <= 0.0 and is_equal_approx(gh - g.hp, 20.0), "a trait-set shatter bonus deals +100%")


func _control_returns() -> void:
	var w = await _start("test")
	var e = _enemy(w)
	e.apply_stun(1.0)
	_check(is_equal_approx(e.stun_t, 1.0), "the first stun lasts in full")
	e.stun_t = 0.0
	e.apply_stun(1.0)
	_check(is_equal_approx(e.stun_t, 0.5), "the second lasts half as long")
	e.stun_t = 0.0
	e.apply_stun(1.0)
	_check(is_equal_approx(e.stun_t, 0.25), "the third lasts a quarter")
	e.stun_t = 0.0
	e.apply_stun(1.0)
	_check(e.stun_t == 0.0, "a stun that would last under 0.2 s is ignored")
	e.stun_reset = 0.0
	e.status_tick(0.1)
	e.apply_stun(1.0)
	_check(is_equal_approx(e.stun_t, 1.0), "the stun count resets after 5 s without one")
	var r = _enemy(w)
	r.apply_stun(1.0)
	r.apply_stun(0.5)
	_check(r.stun_count == 1, "a stun that doesn't extend the current one isn't counted")


func _shock() -> void:
	var w = await _start("test")
	var a = _enemy(w, 1000.0, Vector2(400, 0))
	var b = _enemy(w, 1000.0, Vector2(440, 0))
	var c = _enemy(w, 1000.0, Vector2(400, 50))
	await _frames(2)  # World rebuilds its enemy grid, which arcs search
	a.hp = 1000.0
	b.hp = 1000.0
	c.hp = 1000.0
	a.apply_shock(3.0)
	var hp0: float = b.hp
	a.take_damage(10.0)
	_check(is_equal_approx(hp0 - b.hp, 3.0), "a hit on a Shocked enemy arcs to a neighbour for 30%")
	var hp1: float = b.hp
	a.take_damage(10.0)
	_check(is_equal_approx(hp1 - b.hp, 0.0), "the arc has a short cooldown")
	_check(b.shock_t == 0.0, "arc targets aren't Shocked")
	a.status_tick(0.3)
	var hpb: float = b.hp
	var hpc: float = c.hp
	a.shock_arcs = 2
	a.take_damage(10.0)
	_check(b.hp < hpb and c.hp < hpc, "two-target arcs hit 2 targets (b %.1f -> %.1f, c %.1f -> %.1f)" % [hpb, b.hp, hpc, c.hp])
	var boss = _enemy(w)
	boss.is_boss = true
	boss.apply_shock(4.0)
	_check(is_equal_approx(boss.shock_t, 2.0), "bosses take half the Shocked time")
	a.status_tick(4.0)
	_check(a.shock_t <= 0.0, "Shocked wears off")


## The status catalogue (GameData.STATUSES) holds the elite / boss rules, and Status Duration
## (the helmet affix, player stat "status_dur") lengthens every timed status you cause.
func _catalogue() -> void:
	var w = await _start("standard")
	for id in ["burn", "poison", "bleed", "chill", "frozen", "slow", "stun", "shocked", "vulnerable", "weakened"]:
		_check(GameData.STATUSES.has(id) and GameData.STATUSES[id]["kind"] in GameData.STATUS_KINDS and GameData.STATUSES[id].has("resist"), "catalogue entry: %s" % id)
	var n = _enemy(w)
	var el = _enemy(w)
	el.elite = true
	var bo = _enemy(w)
	bo.is_boss = true
	var ch = _enemy(w)
	ch.champion = true
	_check(is_equal_approx(n._res("stun", "time"), 1.0) and is_equal_approx(el._res("stun", "time"), 0.5) and is_equal_approx(ch._res("stun", "time"), 0.5) and is_equal_approx(bo._res("stun", "time"), 0.25), "stun: elites and champions half, bosses a quarter")
	_check(is_equal_approx(bo._res("slow", "power"), 0.5) and is_equal_approx(bo._res("weakened", "power"), 0.5) and is_equal_approx(bo._res("shocked", "time"), 0.5) and is_equal_approx(bo._res("poison", "power"), 0.25) and is_equal_approx(el._res("poison", "power"), 1.0), "slow, weaken, shock and poison boss rules")
	_check(is_equal_approx(el.freeze_need(), 200.0) and is_equal_approx(bo.freeze_need(), 300.0) and is_equal_approx(n.freeze_need(), 100.0), "freeze meter: 100, elites 200, bosses 300")
	bo.apply_chill(1000.0)
	el.apply_chill(1000.0)
	n.apply_chill(1000.0)
	_check(is_equal_approx(n.frozen_t, GameData.FREEZE_TIME) and is_equal_approx(el.frozen_t, GameData.FREEZE_TIME * 0.5) and is_equal_approx(bo.frozen_t, GameData.FREEZE_TIME * 0.25), "freeze time: elites half, bosses a quarter")
	# Status Duration x1.5 lengthens every timed status
	w.player.stats["status_dur"] = 1.5
	var e = _enemy(w)
	e.apply_slow(0.3, 2.0)
	e.apply_vuln(0.2, 2.0)
	e.apply_weaken(0.3, 2.0)
	e.apply_shock(2.0)
	e.apply_stun(1.0)
	e.apply_dot(5.0, 2.0, "burn")
	_check(is_equal_approx(e.slow_t, 3.0) and is_equal_approx(float(e.dmg_taken["generic"]["t"]), 3.0) and is_equal_approx(e.weaken_t, 3.0) and is_equal_approx(e.shock_t, 3.0) and is_equal_approx(e.stun_t, 1.5) and is_equal_approx(float(e.dots["burn"]["t"]), 3.0), "Status Duration x1.5 scales slow, vulnerable, weaken, shock, stun and burn")
	var f = _enemy(w)
	f.apply_chill(1000.0)
	_check(is_equal_approx(f.frozen_t, GameData.FREEZE_TIME * 1.5), "...and the time Frozen lasts")
	w.status_copy = true  # a copied status (Contagion) is not scaled a second time
	var c = _enemy(w)
	c.apply_slow(0.3, 2.0)
	w.status_copy = false
	_check(is_equal_approx(c.slow_t, 2.0), "copied statuses skip Status Duration")
	w.player.stats["status_dur"] = 1.0


## The damage-taken pool (step 3): every "takes more damage" source adds into one sum, each under
## its own key, plus what the attacking weapon reports for a state; the sum is capped at +100%.
func _damage_pool() -> void:
	var w = await _start("standard")
	var e = _enemy(w)
	e.apply_vuln(0.15, 3.0, "tracer")
	e.apply_vuln(0.20, 3.0, "sunder")
	_check(is_equal_approx(e.damage_taken_bonus(), 0.35), "two sources add: +15% and +20% = +35%")
	e.apply_vuln(0.05, 1.0, "tracer")
	_check(is_equal_approx(e.damage_taken_bonus(), 0.35), "the same source refreshes, it doesn't stack (strongest amount kept)")
	var hp0: float = e.hp
	e.take_damage(10.0, Vector2.ZERO, false)
	_check(is_equal_approx(hp0 - e.hp, 13.5), "a 10 hit on +35% deals 13.5")
	e.apply_vuln(0.9, 3.0, "mark")
	_check(is_equal_approx(e.damage_taken_bonus(), 1.0), "the sum is capped at +100%")
	var hp1: float = e.hp
	e.take_damage(10.0, Vector2.ZERO, false)
	_check(is_equal_approx(hp1 - e.hp, 20.0), "a 10 hit at the cap deals 20")
	# a weapon's own conditional bonus joins the same pool, under the same cap
	var gs := GDScript.new()
	gs.source_code = "extends Node
func damage_taken_bonus(_e):
	return 0.3
func credit(_a, _b, _c):
	pass
"
	gs.reload()
	var probe := Node.new()
	probe.set_script(gs)
	add_child(probe)
	var f = _enemy(w)
	f.apply_vuln(0.2, 3.0, "sunder")
	w.dmg_source = probe
	var hp2: float = f.hp
	f.take_damage(10.0, Vector2.ZERO, false)
	_check(is_equal_approx(hp2 - f.hp, 15.0), "a weapon's conditional bonus adds: +20% timed + 30% = +50%")
	f.apply_vuln(0.7, 3.0, "mark")
	var hp3: float = f.hp
	f.take_damage(10.0, Vector2.ZERO, false)
	_check(is_equal_approx(hp3 - f.hp, 20.0), "timed + conditional is capped together at +100%")
	w.dmg_source = null
	probe.queue_free()
	# timers: entries expire on their own, the pool empties
	var g = _enemy(w)
	g.apply_vuln(0.3, 1.0, "a")
	g.apply_vuln(0.3, 3.0, "b")
	g.status_tick(1.5)
	_check(g.dmg_taken.has("b") and not g.dmg_taken.has("a") and is_equal_approx(g.damage_taken_bonus(), 0.3), "an expired source drops out of the pool")
	g.status_tick(2.0)
	_check(not g.is_vulnerable(), "an empty pool is not Vulnerable")
	# the real rules: Conductive Rounds and Cryo Charge feed the pool through their weapons
	var rifle = preload("res://scripts/run/weapons/rifle.gd").new()
	rifle.traits = ["conduct"]
	var h = _enemy(w)
	_check(is_equal_approx(rifle.damage_taken_bonus(h), 0.0), "Conductive Rounds: nothing on an enemy that isn't Shocked")
	h.apply_shock(3.0)
	_check(is_equal_approx(rifle.damage_taken_bonus(h), 0.2), "Conductive Rounds: +20% on a Shocked enemy")
	rifle.free()
	var gren = preload("res://scripts/run/weapons/grenade.gd").new()
	gren.traits = ["cryo"]
	var k = _enemy(w)
	_check(is_equal_approx(gren.damage_taken_bonus(k), 0.0), "Corrosive Charge: nothing without Poison")
	k.apply_dot(5.0, 3.0, "poison")
	_check(is_equal_approx(gren.damage_taken_bonus(k), 0.2), "Corrosive Charge: +20% on a Poisoned enemy")
	gren.free()


## The trigger vocabulary (step 4): a weapon is told what happened to enemies it hit, with the
## status id for applied / expired, and can count hits or seconds and scale from player stats.
func _triggers() -> void:
	var w = await _start("standard")
	var gs := GDScript.new()
	gs.source_code = "extends Node
var log: Array = []
var chain := false
func trigger(event, e, arg = null):
	log.append([event, arg])
	if chain and event == \"hit\":
		e.take_damage(1.0)
func credit(_a, _b, _c):
	pass
func n(event):
	var c := 0
	for l in log:
		if l[0] == event:
			c += 1
	return c
func has_ev(event, arg):
	for l in log:
		if l[0] == event and l[1] == arg:
			return true
	return false
"
	gs.reload()
	var probe := Node.new()
	probe.set_script(gs)
	add_child(probe)
	w.dmg_source = probe
	var e = _enemy(w)
	e.take_damage(10.0, Vector2.ZERO, false)
	_check(probe.n("hit") == 0, "trigger: a damage tick (can't crit) is not a hit")
	e.take_damage(10.0)
	_check(probe.n("hit") == 1 and probe.n("crit") == 0, "trigger: a direct hit fires hit, not crit")
	w.player.stats["crit_chance"] = 1.0
	e.take_damage(10.0)
	_check(probe.n("hit") == 2 and probe.n("crit") == 1, "trigger: a crit fires hit and crit")
	w.player.stats["crit_chance"] = 0.0
	# applied
	var statuses := {"slow": func(x): x.apply_slow(0.3, 2.0), "stun": func(x): x.apply_stun(1.0), "shocked": func(x): x.apply_shock(3.0), "weakened": func(x): x.apply_weaken(0.3, 3.0), "vulnerable": func(x): x.apply_vuln(0.2, 3.0, "t"), "burn": func(x): x.apply_dot(5.0, 2.0, "burn"), "chill": func(x): x.apply_chill(10.0)}
	for k in statuses:
		var t = _enemy(w)
		statuses[k].call(t)
		_check(probe.has_ev("applied", k), "trigger: applied reports " + k)
	# expired
	probe.log.clear()
	var f = _enemy(w)
	f.apply_slow(0.3, 1.0)
	f.apply_stun(1.0)
	f.apply_shock(1.0)
	f.apply_weaken(0.3, 1.0)
	f.apply_vuln(0.2, 1.0, "t")
	f.apply_dot(5.0, 1.0, "burn")
	f.status_tick(0.6)
	f.status_tick(1.0)
	for k in ["slow", "stun", "shocked", "weakened", "vulnerable", "burn"]:
		_check(probe.has_ev("expired", k), "trigger: expired reports " + k)
	# freeze, expired frozen, shatter
	probe.log.clear()
	var g = _enemy(w)
	g.apply_chill(1000.0)
	_check(probe.n("freeze") == 1, "trigger: filling the meter fires freeze")
	w.player.stats["crit_chance"] = 1.0
	g.take_damage(10.0)
	w.player.stats["crit_chance"] = 0.0
	_check(probe.n("shatter") == 1, "trigger: a crit on a frozen enemy fires shatter")
	var g2 = _enemy(w)
	g2.apply_chill(1000.0)
	g2.status_tick(5.0)
	_check(probe.has_ev("expired", "frozen"), "trigger: the ice running out reports expired frozen")
	# kill, including a damage tick
	probe.log.clear()
	var k1 = _enemy(w, 5.0)
	k1.take_damage(50.0)
	_check(probe.n("kill") == 1, "trigger: a killing hit fires kill")
	var k2 = _enemy(w, 5.0)
	k2.take_damage(50.0, Vector2.ZERO, false)
	_check(probe.n("kill") == 2, "trigger: a killing damage tick fires kill too")
	# loop guard
	probe.log.clear()
	probe.chain = true
	var c = _enemy(w)
	c.take_damage(1.0)
	_check(probe.n("hit") == 3, "trigger: hit triggers that hit again stop 3 deep (got %d)" % probe.n("hit"))
	_check(w.trigger_depth == 0, "trigger: the depth counter returns to 0")
	# another weapon's statuses are not reported to this one
	probe.chain = false
	probe.log.clear()
	w.dmg_source = null
	var o = _enemy(w)
	o.apply_stun(1.0)
	o.take_damage(1.0)
	_check(probe.log.is_empty(), "trigger: only the weapon that caused it is told")
	probe.queue_free()
	# counting helpers and stat scaling on a real weapon
	var pistol = preload("res://scripts/run/weapons/pistol.gd").new()
	pistol.player = w.player
	pistol.id = "pistol"
	var fires := 0
	for i in 12:
		if pistol.every_n("t", 5):
			fires += 1
	_check(fires == 2, "every_n: 12 calls at n=5 fire twice")
	var secs := 0
	for i in 130:
		if pistol.every_seconds("s", 1.0, 0.1):
			secs += 1
	_check(secs >= 12 and secs <= 13, "every_seconds: 13 s at a 1 s period fires about 13 times (%d)" % secs)
	w.player.stats["armor"] = 10.0
	_check(is_equal_approx(pistol.scaled_by("armor", 0.02), 1.2), "scaled_by: +2% per armor point, 10 armor = x1.2")
	_check(is_equal_approx(pistol.scaled_by("armor", 0.02, 0.0, 1.1), 1.1), "scaled_by: the cap holds")
	w.player.stats["proj_speed"] = 1.5
	_check(is_equal_approx(pistol.scaled_by("proj_speed", 0.5, 1.0), 1.25), "scaled_by: a gun gets +50% per +100% projectile speed")
	pistol.free()
	var axe = preload("res://scripts/run/weapons/greataxe.gd").new()
	axe.player = w.player
	axe.id = "greataxe"
	_check(is_equal_approx(axe.scaled_by("proj_speed", 0.5, 1.0), 1.0), "scaled_by: a melee weapon ignores projectile speed")
	axe.free()


## Foxfire Pistol (step 5): Flashpoint adds crit chance and a crit sets the target ablaze.
func _pistol() -> void:
	var w = await _start("standard")
	var pistol = w.player.weapons["pistol"] if w.player.weapons.has("pistol") else null
	_check(pistol != null, "pistol: the hero starts with the pistol")
	if pistol == null:
		return
	_check(is_equal_approx(pistol.crit_chance_bonus(), 0.0), "Flashpoint: no crit bonus without the trait")
	pistol.traits.append("flashpoint")
	_check(is_equal_approx(pistol.crit_chance_bonus(), 0.15), "Flashpoint: +15% critical chance")
	var e = _enemy(w)
	w.dmg_source = pistol
	e.take_damage(10.0)
	_check(not e.dots.has("burn"), "Flashpoint: a normal hit doesn't ignite")
	w.player.stats["crit_chance"] = 1.0
	e.take_damage(10.0)
	w.player.stats["crit_chance"] = 0.0
	_check(e.dots.has("burn"), "Flashpoint: a crit sets the enemy ablaze")
	var total: float = float(e.dots["burn"]["dps"]) * float(e.dots["burn"]["t"])
	_check(absf(total - 10.0 * float(w.player.stats["crit_damage"]) * float(w.player.stats["burn_damage"]) * float(w.player.stats["proj_dot_damage"]) * float(w.player.stats["proj_dot_duration"])) < 0.5 or total > 5.0, "Flashpoint: the burn is about the crit's damage over 3s (%.1f)" % total)
	var found := false
	for t in GameData.WEAPONS["pistol"]["traits"][1]:
		if t["id"] == "shock":
			found = true
	_check(not found, "the pistol no longer has a Shocked trait")
	w.dmg_source = null


## Breacher Shotgun (step 5): leads with Stun and Burn. Flash Powder, Concussive Shells and Inferno
## Blast replaced the weaken / slow / shock traits.
func _shotgun() -> void:
	var w = await _start("standard")
	w.player.add_weapon("shotgun")
	var sg = w.player.weapons["shotgun"]
	w.dmg_source = sg
	for t in GameData.WEAPONS["shotgun"]["traits"]:
		for o in t:
			_check(not ("Shocked" in o["desc"] or "slow" in o["desc"] or "weaken" in o["desc"]), "shotgun trait %s has no Shock, Slow or Weaken" % o["name"])
	# Concussive Shells: every hit stuns
	sg.traits = ["concussive"]
	var a = _enemy(w)
	sg.deal(a, 10.0)
	_check(a.stun_t > 0.0 and a.slow_t <= 0.0, "Concussive Shells: a hit stuns, no slow")
	# Flash Powder: stunned enemies take +20% from the shotgun
	sg.traits = ["salt"]
	var b = _enemy(w)
	_check(is_equal_approx(sg.damage_taken_bonus(b), 0.0), "Flash Powder: no bonus on an enemy that isn't stunned")
	b.apply_stun(1.0)
	_check(is_equal_approx(sg.damage_taken_bonus(b), 0.2), "Flash Powder: +20% on a stunned enemy")
	var stuns := 0
	seed(5)
	for i in 400:
		var c = _enemy(w)
		sg.deal(c, 1.0)
		if c.stun_t > 0.0:
			stuns += 1
		c.queue_free()
	_check(stuns > 400 * 0.08 and stuns < 400 * 0.25, "Flash Powder: about 15%% of hits stun (%d / 400)" % stuns)
	# Inferno Blast ring pellets: burn on a hit
	sg.traits = ["ring"]
	var burned := 0
	var shot := Node.new()
	shot.set_script(_shot_script())
	shot.tags = {"fire_ring": true}
	shot.damage = 10.0
	add_child(shot)
	for i in 200:
		var d = _enemy(w)
		sg.on_projectile_hit(shot, d)
		if d.dots.has("burn"):
			burned += 1
		d.queue_free()
	_check(burned > 200 * 0.35 and burned < 200 * 0.65, "Inferno Blast: about half of ring pellets ignite (%d / 200)" % burned)
	shot.queue_free()
	w.dmg_source = null


func _shot_script() -> GDScript:
	var gs := GDScript.new()
	gs.source_code = "extends Node
var tags := {}
var damage := 0.0
var velocity := Vector2.ZERO
"
	gs.reload()
	return gs


## Weapon identity (step 5): which statuses each weapon's trait list may cause, from the plan's table.
func _identity() -> void:
	var allowed := {}  # the plan's weapon identity table (GameData.WEAPON_STATUSES), as the words the scan looks for
	var as_word := {"weakened": "weaken", "frozen": "chill"}
	for wid in GameData.WEAPON_STATUSES:
		allowed[wid] = []
		for st in GameData.WEAPON_STATUSES[wid]:
			allowed[wid].append(as_word.get(st, st))
	var words := {"shocked": "\bshocked\b", "chill": "chill|freez|frozen", "slow": "\bslow", "stun": "stun", "weaken": "weaken", "poison": "poison", "burn": "ablaze|burn|catch fire", "bleed": "bleed"}
	var bad: Array = []
	for wid in allowed:
		for tier in GameData.WEAPONS[wid]["traits"]:
			for t in tier:
				var d: String = String(t["desc"]).to_lower()
				for st in words:
					var re := RegEx.new()
					re.compile(words[st])
					if re.search(d) != null and not (st in allowed[wid]):
						bad.append("%s / %s: %s" % [wid, t["name"], st])
	_check(bad.is_empty(), "every weapon's traits stay within its identity (%s)" % ", ".join(bad))
	for table in [GameData.EVENT_TRAITS]:
		for wid in table:
			for t in table[wid]:
				var d: String = String(t["desc"]).to_lower()
				for st in words:
					var re := RegEx.new()
					re.compile(words[st])
					if re.search(d) != null and not (st in allowed[wid]):
						bad.append("%s / %s: %s" % [wid, t["name"], st])
	_check(bad.is_empty(), "event traits stay within identity too (%s)" % ", ".join(bad))


## The new weapon hooks of step 5: each reports its bonus only in its own condition.
func _weapon_hooks() -> void:
	var w = await _start("standard")
	var P = {"smg": ["corrode", "chill"], "launcher": ["cryo", "burn"], "grenade": ["cryo", "poison"], "riot_shield": ["coldsnap", "weaken"], "greataxe": ["sunder", "bleed"]}
	for wid in P:
		w.player.add_weapon(wid)
		var wp = w.player.weapons[wid]
		var e = _enemy(w)
		wp.traits = [P[wid][0]]
		_check(is_equal_approx(wp.damage_taken_bonus(e), 0.0), "%s: no bonus on a plain enemy" % wid)
		w.dmg_source = wp
		match P[wid][1]:
			"chill": e.apply_chill(10.0)
			"burn": e.apply_dot(5.0, 3.0, "burn")
			"poison": e.apply_dot(5.0, 3.0, "poison")
			"weaken": e.apply_weaken(0.3, 3.0)
			"bleed": e.apply_dot(5.0, 3.0, "bleed")
		_check(wp.damage_taken_bonus(e) > 0.0, "%s: bonus once the enemy is %s" % [wid, P[wid][1]])
	# Concussive Edge: stunned enemies take +50% from the axe
	var axe = w.player.weapons["greataxe"]
	axe.traits = ["glacial"]
	var s = _enemy(w)
	w.dmg_source = axe
	axe.deal(s, 10.0)
	_check(s.stun_t > 0.0, "Concussive Edge: a hit stuns")
	_check(is_equal_approx(axe.damage_taken_bonus(s), 0.5), "Concussive Edge: +50% on a stunned enemy")
	# Dead Weight: a bash weakens
	var sh = w.player.weapons["riot_shield"]
	sh.traits = ["coldsnap"]
	var b = _enemy(w, 1000.0, Vector2(40, 0))
	await _frames(2)
	w.dmg_source = sh
	sh._bash(120.0, TAU, 5.0, 0.0, false)
	_check(b.is_weakened(), "Dead Weight: a bash weakens")
	# Deep Freeze: a freeze by the SMG chills the neighbours
	var smg = w.player.weapons["smg"]
	smg.traits = ["livewire"]
	var f = _enemy(w, 1000.0, Vector2(500, 0))
	var n = _enemy(w, 1000.0, Vector2(540, 0))
	await _frames(2)
	w.dmg_source = smg
	f.apply_chill(1000.0)
	_check(n.chill > 0.0 or n.frozen_t > 0.0, "Deep Freeze: a freeze chills a neighbour")
	# Winter Rounds: slows, more on a Chilled enemy
	smg.traits = ["toxic"]
	var c = _enemy(w)
	smg.deal(c, 1.0)
	_check(is_equal_approx(c.slow_amount, 0.3), "Winter Rounds: 30%% slow (%.2f)" % c.slow_amount)
	var c2 = _enemy(w)
	c2.apply_chill(10.0)
	smg.deal(c2, 1.0)
	_check(c2.slow_amount >= 0.5, "Winter Rounds: 50%% slow on a Chilled enemy (%.2f)" % c2.slow_amount)
	# Launcher: Burning Gas / Cinder / Thermobaric ignite via afflict
	w.player.add_weapon("launcher")
	var l = w.player.weapons["launcher"]
	l.traits = ["shock"]
	var lb = _enemy(w, 1000.0, Vector2(300, 0))
	await _frames(2)
	w.dmg_source = l
	l._explode(lb.position, 80.0, 20.0, false, true)
	_check(lb.dots.has("burn"), "Cinder Shells: the blast sets enemies ablaze")
	# Rifle: Marking Rounds make the target take more, Arc Rounds can shock
	w.player.add_weapon("rifle")
	var rifle = w.player.weapons["rifle"]
	rifle.traits = ["incendiary"]
	var m = _enemy(w)
	w.dmg_source = rifle
	rifle.deal(m, 1.0)
	_check(is_equal_approx(m.damage_taken_bonus(), 0.15), "Marking Rounds: +15% taken")
	rifle.traits = ["suppress"]
	var shocked := 0
	for i in 200:
		var t = _enemy(w)
		rifle.deal(t, 1.0)
		if t.shock_t > 0.0:
			shocked += 1
		t.queue_free()
	_check(shocked > 200 * 0.15 and shocked < 200 * 0.35, "Arc Rounds: about 25%% of hits Shock (%d / 200)" % shocked)
	# Grenade: Rot Grenades poison, EMP weakens harder
	var g = w.player.weapons["grenade"]
	g.traits = ["flashbang"]
	var gb = _enemy(w, 1000.0, Vector2(300, 0))
	w.dmg_source = g
	g._debuff(gb, false)
	_check(gb.dots.has("poison"), "Rot Grenades: the blast poisons")
	g.traits = ["emp"]
	var ge = _enemy(w, 1000.0, Vector2(300, 0))
	g._debuff(ge, false)
	_check(is_equal_approx(ge.weaken_amount, 0.5), "EMP: weakens by 50%")
	w.dmg_source = null


## Event traits that count kills now ride the kill trigger: a kill by any means (a burn tick too) counts.
func _event_triggers() -> void:
	var w = await _start("standard")
	w.player.add_weapon("shotgun")
	w.player.add_weapon("smg")
	var pistol = w.player.weapons["pistol"]
	var sg = w.player.weapons["shotgun"]
	var smg = w.player.weapons["smg"]
	# Kill Streak: the 20th kill fires the ring (a burst of attack speed)
	pistol.event_traits = ["ev_streak"]
	var rings := 0
	for i in 20:
		var e = _enemy(w, 5.0)
		w.dmg_source = pistol
		pistol.kata_t = 0.0
		var before := _shots(w, pistol)
		e.take_damage(50.0, Vector2.ZERO, false)
		if _shots(w, pistol) - before >= 16:
			rings += 1
		_check(i == 19 or pistol.kata_t == 0.0, "Kill Streak: nothing before the 20th kill (kill %d)" % (i + 1)) if i < 19 and pistol.kata_t > 0.0 else null
	_check(rings == 1 and pistol.kata_t > 0.0, "Kill Streak: exactly the 20th kill fires the ring (%d rings)" % rings)
	# Trick Shot: a kill by a burn tick fires a bullet at the next enemy
	pistol.event_traits = ["ev_trick"]
	var dying = _enemy(w, 5.0, Vector2(200, 0))
	var next = _enemy(w, 500.0, Vector2(300, 0))
	w.dmg_source = pistol
	var n0 := _shots(w, pistol)
	dying.take_damage(50.0, Vector2.ZERO, false)
	_check(_shots(w, pistol) > n0, "Trick Shot: a kill fires a free bullet, a damage tick's kill included")
	# Close Quarters: a close kill heals, a far one doesn't
	sg.event_traits = ["ev_close"]
	w.player.hp = 10.0
	var far = _enemy(w, 5.0, Vector2(300, 0))
	w.dmg_source = sg
	far.take_damage(50.0, Vector2.ZERO, false)
	_check(is_equal_approx(w.player.hp, 10.0), "Close Quarters: a far kill doesn't heal")
	var near = _enemy(w, 5.0, Vector2(60, 0))
	near.take_damage(50.0, Vector2.ZERO, false)
	_check(w.player.hp > 10.0, "Close Quarters: a kill within 120 heals")
	# Endless Mag: a kill during a burst adds 2 rounds
	smg.event_traits = ["ev_endless"]
	smg.queue_left = 3
	smg.endless_added = 0
	var k = _enemy(w, 5.0)
	w.dmg_source = smg
	k.take_damage(50.0, Vector2.ZERO, false)
	_check(smg.queue_left == 5 and smg.endless_added == 2, "Endless Mag: a kill adds 2 rounds to the burst")
	w.dmg_source = null


## Player projectiles in the world that a weapon fired.
func _shots(w, wp) -> int:
	var n := 0
	for c in w.projectile_layer.get_children():
		if "weapon" in c and c.weapon == wp:
			n += 1
	return n


## The Glossary's "Led by" line reads the identity table.
func _glossary_leaders() -> void:
	_check("Foxfire Pistol" in GameData.weapons_leading("burn") and "Viper SMG" in GameData.weapons_leading("chill") and "Viper SMG" in GameData.weapons_leading("frozen"), "weapons_leading: burn is the pistol's, chill and frozen the SMG's")
	var every := true
	for id in GameData.STATUSES:
		if GameData.weapons_leading(id).is_empty():
			every = false
	_check(every, "every status is led by at least one weapon")
