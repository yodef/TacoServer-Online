local mType = Game.createMonsterType("Golden Plunderer")
local monster = {}

monster.description = "a golden plunderer"
monster.experience = 5000
monster.outfit = {
	lookType = 1567,
	lookHead = 0,
	lookBody = 0,
	lookLegs = 0,
	lookFeet = 0,
	lookAddons = 0,
	lookMount = 0,
}

monster.health = 15000
monster.maxHealth = 15000
monster.race = "undead"
monster.corpse = 39538
monster.speed = 115
monster.manaCost = 0

monster.changeTarget = {
	interval = 2000,
	chance = 20,
}

monster.strategiesTarget = {
	nearest = 100,
}

monster.flags = {
	summonable = false,
	attackable = true,
	hostile = true,
	convinceable = false,
	pushable = false,
	rewardBoss = false,
	illusionable = false,
	canPushItems = true,
	canPushCreatures = true,
	staticAttackChance = 90,
	targetDistance = 1,
	runHealth = 15000, -- Always tries to flee from hunters!
	healthHidden = false,
	isBlockable = false,
	canWalkOnEnergy = true,
	canWalkOnFire = true,
	canWalkOnPoison = true,
}

monster.light = {
	level = 6,
	color = 212,
}

monster.voices = {
	interval = 4000,
	chance = 45,
	{ text = "Catch me if you can!", yell = false },
	{ text = "My treasures! Stay back!", yell = false },
	{ text = "*clink clink*", yell = false },
}

monster.loot = {
	{ id = 3043, chance = 100000, minCount = 20, maxCount = 50 }, -- crystal coins
	{ id = 22722, chance = 100000, minCount = 15, maxCount = 40 }, -- copper tokens
	{ id = 22516, chance = 75000, minCount = 3, maxCount = 8 }, -- silver tokens
	{ id = 22721, chance = 35000, minCount = 1, maxCount = 3 }, -- gold tokens
	{ id = 37109, chance = 100000, minCount = 3, maxCount = 6 }, -- slivers
}

monster.attacks = {}

monster.defenses = {
	defense = 25,
	armor = 25,
	{ name = "speed", interval = 4000, chance = 30, speedChange = 180, effect = CONST_ME_MAGIC_GREEN, target = false, duration = 3000 },
}

monster.elements = {
	{ type = COMBAT_PHYSICALDAMAGE, percent = 0 },
	{ type = COMBAT_ENERGYDAMAGE, percent = 0 },
	{ type = COMBAT_EARTHDAMAGE, percent = 0 },
	{ type = COMBAT_FIREDAMAGE, percent = 0 },
	{ type = COMBAT_LIFEDRAIN, percent = 0 },
	{ type = COMBAT_MANADRAIN, percent = 0 },
	{ type = COMBAT_DROWNDAMAGE, percent = 0 },
	{ type = COMBAT_ICEDAMAGE, percent = 0 },
	{ type = COMBAT_HOLYDAMAGE, percent = 0 },
	{ type = COMBAT_DEATHDAMAGE, percent = 0 },
}

monster.immunities = {
	{ type = "paralyze", condition = false },
	{ type = "outfit", condition = true },
	{ type = "invisible", condition = true },
	{ type = "bleed", condition = false },
}

mType:register(monster)
