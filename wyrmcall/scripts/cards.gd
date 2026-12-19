class_name CardDB
extends RefCounted
## All card definitions for Wyrmcall. Add new dragons or spells here.
##
## Dragon fields: cost, atk, hp, size (visual scale), keywords.
## Spell fields: cost, effect (damage/buff/heal/aoe), amount, target (enemy/ally/none).
##
## To replace a placeholder dragon with a real 3D model, drop a GLB file at
## res://assets/models/<card_id>.glb (e.g. assets/models/frost_drake.glb).

const ELEMENT_COLORS := {
	"fire": Color(1.0, 0.38, 0.12),
	"ice": Color(0.45, 0.82, 1.0),
	"storm": Color(0.72, 0.58, 1.0),
	"earth": Color(0.4, 0.78, 0.3),
	"shadow": Color(0.62, 0.25, 0.85),
	"spell": Color(1.0, 0.82, 0.3),
}

const KEYWORD_TEXT := {
	"swift": "Swift: can attack the turn it is summoned.",
}

const CARDS := {
	"ember_whelp": {
		"name": "Ember Whelp", "type": "dragon", "element": "fire",
		"cost": 1, "atk": 2, "hp": 2, "size": 0.72,
		"text": "A hatchling with a hot temper.",
		"look": {"arch": "dragon", "legs": 4, "wings": 0.7, "neck": 0.75, "bulk": 1.2, "horns": "nub", "spikes": 5, "veins": 0.5, "base": Color(0.85, 0.27, 0.08), "back": Color(0.45, 0.08, 0.03), "belly": Color(1.0, 0.75, 0.35), "accent": Color(1.0, 0.5, 0.1), "horn": Color(0.95, 0.85, 0.65)},
	},
	"frost_drake": {
		"name": "Frost Drake", "type": "dragon", "element": "ice",
		"cost": 2, "atk": 2, "hp": 4, "size": 0.8,
		"text": "Its scales are cold enough to crack steel.",
		"look": {"arch": "dragon", "legs": 4, "wings": 0.9, "neck": 1.0, "bulk": 0.95, "horns": "long", "spikes": 9, "veins": 0.0, "crystal": true, "base": Color(0.5, 0.75, 0.92), "back": Color(0.15, 0.32, 0.55), "belly": Color(0.9, 0.95, 1.0), "accent": Color(0.5, 0.9, 1.0), "horn": Color(0.75, 0.95, 1.0)},
	},
	"storm_wyvern": {
		"name": "Storm Wyvern", "type": "dragon", "element": "storm",
		"cost": 3, "atk": 3, "hp": 3, "size": 0.85, "keywords": ["swift"],
		"text": "Strikes with the speed of lightning.",
		"look": {"arch": "dragon", "legs": 2, "wings": 1.25, "neck": 1.1, "bulk": 0.85, "horns": "swept", "spikes": 6, "veins": 0.7, "base": Color(0.38, 0.33, 0.68), "back": Color(0.12, 0.1, 0.3), "belly": Color(0.85, 0.8, 1.0), "accent": Color(0.7, 0.6, 1.0), "horn": Color(0.9, 0.9, 1.0)},
	},
	"moss_wyrm": {
		"name": "Moss Wyrm", "type": "dragon", "element": "earth",
		"cost": 3, "atk": 2, "hp": 6, "size": 0.9,
		"text": "Ancient, patient and very hard to kill.",
		"look": {"arch": "dragon", "legs": 4, "wings": 0.0, "neck": 0.8, "bulk": 1.3, "horns": "ram", "spikes": 8, "veins": 0.25, "base": Color(0.3, 0.48, 0.18), "back": Color(0.12, 0.25, 0.08), "belly": Color(0.75, 0.68, 0.42), "accent": Color(0.5, 1.0, 0.3), "horn": Color(0.55, 0.45, 0.3)},
	},
	"void_serpent": {
		"name": "Void Serpent", "type": "dragon", "element": "shadow",
		"cost": 4, "atk": 5, "hp": 3, "size": 0.9,
		"text": "Born where starlight goes to die.",
		"look": {"arch": "serpent", "legs": 0, "wings": 0.6, "neck": 1.0, "bulk": 1.0, "horns": "swept", "spikes": 11, "veins": 0.9, "base": Color(0.25, 0.1, 0.36), "back": Color(0.06, 0.02, 0.1), "belly": Color(0.6, 0.4, 0.75), "accent": Color(0.85, 0.3, 1.0), "horn": Color(0.2, 0.15, 0.25)},
	},
	"magma_tyrant": {
		"name": "Magma Tyrant", "type": "dragon", "element": "fire",
		"cost": 5, "atk": 6, "hp": 5, "size": 1.05,
		"text": "Volcanoes erupt when it wakes.",
		"look": {"arch": "dragon", "legs": 4, "wings": 1.0, "neck": 0.9, "bulk": 1.35, "horns": "ram", "spikes": 9, "veins": 1.6, "base": Color(0.18, 0.07, 0.05), "back": Color(0.08, 0.03, 0.02), "belly": Color(0.5, 0.2, 0.08), "accent": Color(1.0, 0.4, 0.05), "horn": Color(0.15, 0.1, 0.08)},
	},
	"glacier_matriarch": {
		"name": "Glacier Matriarch", "type": "dragon", "element": "ice",
		"cost": 6, "atk": 5, "hp": 9, "size": 1.1,
		"text": "Mother of a thousand frozen peaks.",
		"look": {"arch": "dragon", "legs": 4, "wings": 1.1, "neck": 1.05, "bulk": 1.15, "horns": "crown", "spikes": 11, "veins": 0.3, "crystal": true, "base": Color(0.75, 0.87, 0.95), "back": Color(0.35, 0.55, 0.72), "belly": Color(1.0, 1.0, 1.0), "accent": Color(0.6, 0.95, 1.0), "horn": Color(0.8, 0.97, 1.0)},
	},
	"sky_sovereign": {
		"name": "Sky Sovereign", "type": "dragon", "element": "storm",
		"cost": 7, "atk": 7, "hp": 7, "size": 1.15, "keywords": ["swift"],
		"text": "The storm itself bows to it.",
		"look": {"arch": "dragon", "legs": 4, "wings": 1.4, "neck": 1.1, "bulk": 1.0, "horns": "long", "spikes": 9, "veins": 0.5, "base": Color(0.95, 0.78, 0.32), "back": Color(0.55, 0.35, 0.08), "belly": Color(1.0, 0.95, 0.8), "accent": Color(1.0, 0.9, 0.5), "horn": Color(1.0, 1.0, 0.9)},
	},
	"fireball": {
		"name": "Fireball", "type": "spell", "element": "spell",
		"cost": 2, "effect": "damage", "amount": 3, "target": "enemy",
		"text": "Deal 3 damage to an enemy dragon.",
	},
	"dragons_roar": {
		"name": "Dragon's Roar", "type": "spell", "element": "spell",
		"cost": 1, "effect": "buff", "amount": 2, "target": "ally",
		"text": "Give one of your dragons +2 ATK.",
	},
	"healing_ember": {
		"name": "Healing Ember", "type": "spell", "element": "spell",
		"cost": 2, "effect": "heal", "amount": 6, "target": "none",
		"text": "Restore 6 Vitality to yourself.",
	},
	"meteor_storm": {
		"name": "Meteor Storm", "type": "spell", "element": "spell",
		"cost": 5, "effect": "aoe", "amount": 2, "target": "none",
		"text": "Deal 2 damage to every enemy dragon.",
	},
}

const DECK_LIST := [
	"ember_whelp", "ember_whelp", "ember_whelp",
	"frost_drake", "frost_drake", "frost_drake",
	"storm_wyvern", "storm_wyvern",
	"moss_wyrm", "moss_wyrm",
	"void_serpent", "void_serpent",
	"magma_tyrant", "magma_tyrant",
	"glacier_matriarch",
	"sky_sovereign",
	"fireball", "fireball",
	"dragons_roar", "dragons_roar",
	"healing_ember",
	"meteor_storm",
]


static func get_card(id: String) -> Dictionary:
	var c: Dictionary = CARDS[id].duplicate(true)
	c["id"] = id
	return c


static func build_deck() -> Array:
	var deck: Array = []
	for id in DECK_LIST:
		deck.append(get_card(id))
	deck.shuffle()
	return deck


static func describe(c: Dictionary) -> String:
	var lines: Array[String] = []
	lines.append("[%d]  %s" % [c["cost"], c["name"]])
	if c["type"] == "dragon":
		lines.append("%s DRAGON" % String(c["element"]).to_upper())
		lines.append("ATK %d    HP %d" % [c["atk"], c["hp"]])
		for k in c.get("keywords", []):
			lines.append(KEYWORD_TEXT.get(k, k))
	else:
		lines.append("SPELL")
	lines.append(c["text"])
	return "\n".join(lines)
