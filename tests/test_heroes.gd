extends RefCounted
## Stand-in heroes for tests that want one hero per weapon. They are not in the game: add() puts them
## into GameData.HEROES for the test run only.

const HEROES := {
	"wren": {
		"disabled": true,
		"name": "Wren", "title": "Apprentice Mage", "rarity": 0, "color": Color("6fc3ff"),
		"hp": 100, "speed": 210.0, "weapon": "pistol", "perk": {"xp_pct": 0.10},
	},
	"pip": {
		"disabled": true,
		"name": "Pip", "title": "Nimble Scout", "rarity": 0, "color": Color("9be36b"),
		"hp": 80, "speed": 245.0, "weapon": "smg", "perk": {"magnet_pct": 0.25},
	},
	"brakka": {
		"disabled": true,
		"name": "Brakka", "title": "Ironhide Warden", "rarity": 1, "color": Color("d98a4e"),
		"hp": 150, "speed": 180.0, "weapon": "riot_shield", "perk": {"armor": 2},
	},
	"vesper": {
		"disabled": true,
		"name": "Vesper", "title": "Storm Witch", "rarity": 1, "color": Color("b387ff"),
		"hp": 95, "speed": 215.0, "weapon": "launcher", "perk": {"might_pct": 0.15},
	},
	"solenne": {
		"disabled": true,
		"name": "Solenne", "title": "Dawn Saint", "rarity": 2, "color": Color("ffe07a"),
		"hp": 130, "speed": 210.0, "weapon": "shotgun", "perk": {"regen": 1.0, "area_pct": 0.20},
	},
	"tock": {
		"disabled": true,
		"name": "Tock", "title": "Clockwork Sapper", "rarity": 0, "color": Color("c9a35a"),
		"hp": 105, "speed": 200.0, "weapon": "rifle", "perk": {"attack_speed": 0.09},
	},
}


static func add(heroes: Dictionary) -> void:
	for id in HEROES:
		heroes[id] = HEROES[id].duplicate(true)
