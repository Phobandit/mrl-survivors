extends RefCounted
## Tiered chests (GAME_MODES "tier_chests", Test Lab): every chest offers cards from different
## categories of upgrade. Design and numbers: feedback/chest_tiers_plan.md. World keeps the queue
## and the pause; this rolls the cards and pays out what was picked. All numbers are placeholders.

const TIER_NAMES := {"lesser": "LESSER CHEST", "greater": "GREATER CHEST", "grand": "GRAND CHEST"}
const TIER_COLORS := {"lesser": Color("9fc27a"), "greater": Color("e07bff"), "grand": Color("ffc94d")}

# What each source drops: its tier, and the chance its chest holds a weapon trait / relic card.
const SOURCES := {
	"elite": {"name": "Elite", "tier": "lesser", "trait": 0.15, "relic": 0.03},
	"outpost": {"name": "Outpost", "tier": "lesser", "trait": 0.15, "relic": 0.03},
	"event": {"name": "Event", "tier": "greater", "trait": 0.35, "relic": 0.2},
	"garrison": {"name": "Garrison", "tier": "greater", "trait": 0.9, "relic": 0.2},
	"stronghold": {"name": "Stronghold", "tier": "grand", "trait": 0.5, "relic": 0.75},
	"vault": {"name": "Vault Guardian", "tier": "grand", "trait": 0.5, "relic": 0.75},
}

# Per tier: cards dealt; hero package (picks and rarity floor when chosen, the two possible random
# rolls as [upgrades, floor]); currency (chosen / random amounts); crystals beside a random relic.
# Rarity floors: 1 Rare, 2 Epic.
const TIERS := {
	"lesser": {"cards": 2, "picks": 1, "floor": 1, "random": [[2, 1]],
		"crystals": 12, "tokens": 1, "random_crystals": 30, "random_tokens": 2, "relic_bonus": 10},
	"greater": {"cards": 3, "picks": 2, "floor": 1, "random": [[3, 1], [2, 2]],
		"crystals": 20, "tokens": 1, "random_crystals": 50, "random_tokens": 2, "relic_bonus": 20},
	"grand": {"cards": 3, "picks": 2, "floor": 2, "random": [[3, 2]],
		"crystals": 40, "tokens": 2, "random_crystals": 100, "random_tokens": 3, "relic_bonus": 40},
}

const RANDOM_CHANCE := 0.5  # a card is random (bigger) rather than the player's choice


## The cards of one chest from `source`: {"cat", "random", "title", "desc", ...}. A category with
## nothing to give never gets a card (crystals are always there, so a chest is never empty).
## world.trait_pity: a Garrison that offered no trait guarantees one at the next Garrison.
static func roll(world, source: String) -> Array:
	var src: Dictionary = SOURCES[source]
	var t: Dictionary = TIERS[src["tier"]]
	var p = world.player
	var cards: Array = []

	if not p.get_trait_options().is_empty():
		var sure: bool = source == "garrison" and world.trait_pity
		var hit: bool = sure or randf() < float(src["trait"])
		if source == "garrison":
			world.trait_pity = not hit
		if hit:
			cards.append({"cat": "trait", "random": false, "title": "Weapon trait",
				"desc": "Choose a weapon's next trait, from its three paths."})
	if not world.event_trait_pool().is_empty() and randf() < float(src["relic"]):
		cards.append(_relic_card(t, randf() < RANDOM_CHANCE))

	var fillers := ["weapon", "hero", "currency"]
	var has_new: bool = not p.weapon_reward_options("new", 1).is_empty()
	if source == "outpost":  # Outposts are still where new weapons come from
		var empty: int = clampi(p.MAX_WEAPONS - p.weapons.size(), 0, 2)
		if has_new and cards.size() < int(t["cards"]) and randf() < float(GameData.OUTPOST_NEW_WEAPON_CHANCE[empty]):
			cards.append(_new_weapon_card(randf() < RANDOM_CHANCE))
	elif has_new:
		fillers.append("new_weapon")
	fillers.shuffle()
	for cat in fillers:
		if cards.size() >= int(t["cards"]):
			break
		var random := randf() < RANDOM_CHANCE
		match cat:
			"weapon":
				if not p.weapon_reward_options("level", 1).is_empty():
					cards.append({"cat": "weapon", "random": random, "title": "Weapon level",
						"desc": "Two levels for a random weapon of yours." if random else "One level for the weapon you choose."})
			"new_weapon":
				cards.append(_new_weapon_card(random))
			"hero":
				if p.has_any_option():
					cards.append(_hero_card(t, random))
			"currency":
				cards.append(_currency_card(t, random))
	cards.shuffle()
	return cards


static func _new_weapon_card(random: bool) -> Dictionary:
	return {"cat": "new_weapon", "random": random, "title": "New weapon",
		"desc": "A random new weapon, already at level 2." if random else "Choose a new weapon."}


static func _relic_card(t: Dictionary, random: bool) -> Dictionary:
	return {"cat": "relic", "random": random, "title": "Relic",
		"desc": "A random relic and %d crystals." % int(t["relic_bonus"]) if random else "Choose one of up to three relics."}


static func _hero_card(t: Dictionary, random: bool) -> Dictionary:
	if random:
		var r: Array = t["random"].pick_random()
		return {"cat": "hero", "random": true, "title": "Hero package", "count": r[0], "floor": r[1],
			"desc": "%d random upgrades, each %s or better." % [r[0], GameData.GENERIC_TIER_NAMES[r[1]]]}
	var picks := int(t["picks"])
	return {"cat": "hero", "random": false, "title": "Hero package", "count": picks, "floor": t["floor"],
		"desc": "%d free %s, each %s or better." % [picks, "pick" if picks == 1 else "picks", GameData.GENERIC_TIER_NAMES[t["floor"]]]}


static func _currency_card(t: Dictionary, random: bool) -> Dictionary:
	return {"cat": "currency", "random": random, "title": "Currency",
		"desc": "A random currency, more of it: %d crystals or %d of one Silver currency." % [t["random_crystals"], t["random_tokens"]] if random
			else "Choose: %d crystals or %d Silver Sigil, Key or Ingot." % [t["crystals"], t["tokens"]]}


## The currencies a chosen currency card offers: {"currency", "amount", "title", "desc"}.
static func currency_choices(tier: String) -> Array:
	var t: Dictionary = TIERS[tier]
	var out: Array = [{"currency": "crystals", "amount": int(t["crystals"])}]
	for id in GameData.ELITE_TOKENS:
		out.append({"currency": id, "amount": int(t["tokens"])})
	for c in out:
		c["title"] = GameData.currency_text(c["currency"], c["amount"])
		c["desc"] = GameData.CURRENCIES[c["currency"]]["source"]
	return out


static func pay(world, currency: String, amount: int) -> String:
	if currency == "crystals":
		world.crystals_found += amount
	else:
		world._add_token(currency, amount)
	return GameData.currency_text(currency, amount)


## Pays a random card out at once; returns the lines telling the player what they got.
static func resolve_random(world, tier: String, card: Dictionary) -> Array:
	var t: Dictionary = TIERS[tier]
	var p = world.player
	var lines: Array = []
	match card["cat"]:
		"weapon":
			var opts: Array = p.weapon_reward_options("level", 99)
			if not opts.is_empty():
				var id: String = opts.pick_random()["id"]
				var w = p.weapons[id]
				var before: int = w.level
				for i in 2:
					if w.level < w.max_level():
						p.apply_upgrade({"kind": "weapon", "id": id})
				lines.append({"title": GameData.WEAPONS[id]["name"], "desc": "Level %d to %d." % [before, w.level]})
		"new_weapon":
			var opts: Array = p.weapon_reward_options("new", 99)
			if not opts.is_empty():
				var id: String = opts.pick_random()["id"]
				p.apply_upgrade({"kind": "weapon", "id": id})
				p.apply_upgrade({"kind": "weapon", "id": id})
				lines.append({"title": GameData.WEAPONS[id]["name"], "desc": "A new weapon, at level 2."})
		"relic":
			var pool: Array = world.event_trait_pool()
			if not pool.is_empty():
				var r: Dictionary = pool.pick_random()
				p.weapons[r["weapon"]].add_event_trait(r["trait"]["id"])
				world.event_traits_taken.append(r["trait"]["id"])
				p._recalc()
				lines.append({"title": "%s  (%s)" % [r["trait"]["name"], GameData.WEAPONS[r["weapon"]]["name"]], "desc": r["trait"]["desc"]})
			lines.append({"title": pay(world, "crystals", int(t["relic_bonus"])), "desc": "Beside the relic."})
		"hero":
			for c in p.bonus_options(int(card["count"]), [], int(card["floor"])):
				p.apply_upgrade(c)
				lines.append({"title": GameData.GENERIC_TRAITS[c["id"]]["name"], "desc": "%s upgrade." % GameData.GENERIC_TIER_NAMES[c["tier"]]})
		"currency":
			var id: String = "crystals" if randf() < 0.5 else GameData.ELITE_TOKENS.pick_random()
			var amount := int(t["random_crystals"] if id == "crystals" else t["random_tokens"])
			lines.append({"title": pay(world, id, amount), "desc": "Added to your wallet."})
	return lines
