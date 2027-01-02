extends RefCounted
## What each upgrade does, in a line or two: for whoever points at it on a hero's card (hero_card.gd). The numbers
## are those of one pick, as on the cards in main.gd and wares.gd. Loaded by path.

const TEXT := {
	"Whetstone": "+20% damage", "Quick hands": "+15% attack speed", "Swift boots": "+10% move speed\n-20% hero move cooldown",
	"Stout heart": "+25 max health\nHeals 0.5 a second", "Lodestone": "+75% pickup range, +5% move speed\n40% chance of an extra coin per kill",
	"Feather cloak": "+1 jump in the air", "Lucky charm": "+10% crit chance", "Long reach": "+12% range\n+8% damage",
	"Leech moss": "Kills heal 1\n6% of hits heal 1 too", "Thick hide": "-10% damage taken\nEvery hit is 2 lower too", "Focus": "-20% ability cooldown",
	"Barbed tips": "Shots pierce 1 more enemy\n+15% damage", "Executioner": "+100% damage to enemies\nunder 30% health",
	"Giant slayer": "+30% damage to bosses\nand mini bosses", "Frost rime": "15% chance to slow on hit\n+5% damage",
	"Bloodrush": "+25% attack speed for 3 s\nafter a kill", "Second wind": "Under 40% health:\nheal 5% a second", "Scavenger": "+25% experience\n+75% item drops",
	"Static field": "Zaps enemies near you\nevery 0.6 s", "Hired sporeling": "A friend for life\nFights with 60% of your damage",
	"Spore nova": "A pulse of 2x damage\nwithin 6 m, every 5 s", "Death blossom": "Kills explode for 0.35x damage\non whatever stands close by",
	"Orbiting orbs": "+2 circling orbs", "Orbiting blades": "2 blades circle you\n0.45x damage per cut", "Glass cannon": "+50% damage\n-30% max health",
	"Second heart": "Cheats death once\nBack up with 40% health", "Overcharge": "+25% damage for 5 s after your ability\n-25% ability cooldown", "Gilded touch": "2x coins",
	"Chain spark": "Lightning jumps to 3 more enemies\nevery 3rd attack", "Thornhide": "Hits back for 3x damage\nwhen an enemy hits you",
	"Berserker's rhythm": "+15% attack speed, and up to\n+50% more the lower your health", "Troll blood": "+60 max health", "Boots of the gale": "+20% move speed, +1 jump\n-30% hero move cooldown",
	"Dragon's hoard": "2x pickup range\n+20% experience", "Assassin's eye": "+20% crit chance\nCrits deal 2.5x", "Hydra fangs": "Shots pierce 2 more enemies\n+25% damage",
	"Heart of the mountain": "-25% damage taken\n+40 max health",
	# cavern upgrades (cavern_cards.gd)
	"Blast cap": "Boom shrooms never hurt you\nYours blast 40% wider", "Boom garden": "A boom shroom sprouts behind you\nevery few seconds",
	"Hungry ground": "A snapjaw bursts up under an enemy\nevery few seconds, and heals you", "Spring heels": "Jumping blasts all around you\nMuch harder off a bounce cap",
	"Meteor cap": "Coming down from a double jump slams\nToy landings hit twice as hard", "Bloom heart": "Every 30 kills a bloom grows by you\nBlooms heal 50% more, +25% damage for 8 s",
	"Shroom piper": "Shroomlings run to you\n+2% damage for each, up to 24%", "Puffball": "Hold jump to float down\nSpores rain on enemies under you",
	"Pocket cap": "Your hero moves leave a bounce cap", "Shy cap": "Shrugs off one hit\nnow and then", "Updraft": "Your ability also blows\nenemies away and slows them",
}

static func of(main: Node, p, name: String) -> String:
	if main == null:
		return TEXT.get(name, "")
	var evos: Dictionary = main.proto.EVOS
	if evos.has(name):
		return "%s\nCombo: %s + %s" % [evos[name]["desc"], evos[name]["needs"][0], evos[name]["needs"][1]]
	var said := ""
	if name.begins_with("Twin "):
		said = main._shots_desc(p, 1)
	elif name == DungeonTheme.s("barrage"):
		said = main._shots_desc(p, 2, "+20% damage")
	elif name == "Runeforged " + DungeonTheme.s("shots"):
		said = "+45% damage"
	else:
		said = TEXT.get(name, main.spare.text_of(name))
	for id in main.WARES.WARES:
		if main.WARES.WARES[id]["name"] == name and (said == "" or (p.trades.has(id) and not main.proto.board_state(p)["picked"].has(name))):
			return main.WARES.WARES[id]["desc"]
	return said
