local internalNpcName = "Rotem Valos"
local npcType = Game.createNpcType(internalNpcName)
local npcConfig = {}

npcConfig.name = internalNpcName
npcConfig.description = internalNpcName

npcConfig.health = 100
npcConfig.maxHealth = npcConfig.health
npcConfig.walkInterval = 0
npcConfig.walkRadius = 2

npcConfig.outfit = {
	lookType = 335,
	lookHead = 79,
	lookBody = 77,
	lookLegs = 79,
	lookFeet = 94,
	lookAddons = 2,
}

npcConfig.flags = {
	floorchange = false,
}

npcConfig.voices = {
	interval = 30000,
	chance = 20,
	{text = 'Trade your copper tokens for useful equipment!'}
}

-- Items less than LV50
npcConfig.currency = 22722
npcConfig.shop = { --copper token price 1k ea
	--helmets
	{ itemName = "silver token", clientId = 22516, buy = 10},
	{ itemName = "bonelord helmet", clientId = 3408, buy = 6},
	{ itemName = "cobra crown", clientId = 11674, buy = 15},
	{ itemName = "crown helmet", clientId = 3385, buy = 4},
	{ itemName = "crusader helmet", clientId = 3391, buy = 10},
	{ itemName = "demon helmet", clientId = 3387, buy = 66},
	{ itemName = "hat of the mad", clientId = 3210, buy = 7},
	{ itemName = "royal helmet", clientId = 3392, buy = 35},
	{ itemName = "skull helmet", clientId = 5741, buy = 45},
	{ itemName = "warrior helmet", clientId = 3369, buy = 7},
	{ itemName = "wood cape", clientId = 3575, buy = 7},
	--armors
	{ itemName = "blue robe", clientId = 3567, buy = 11},
	{ itemName = "crown armor", clientId = 3381, buy = 13},
	{ itemName = "dragon scale mail", clientId = 3386, buy = 50},
	{ itemName = "focus cape", clientId = 8043, buy = 8},
	{ itemName = "golden armor", clientId = 3360, buy = 25},
	{ itemName = "knight armor", clientId = 3370, buy = 5},
	{ itemName = "paladin armor", clientId = 8063, buy = 25},
	--legs
	{ itemName = "blue legs", clientId = 645, buy = 20},
	{ itemName = "crown legs", clientId = 3382, buy = 15},	
	{ itemName = "golden legs", clientId = 3364, buy = 45},
	{ itemName = "knight legs", clientId = 3371, buy = 6},
	{ itemName = "zaoan legs", clientId = 10387, buy = 50},
	--shields	
	{ itemName = "crown shield", clientId = 3419, buy = 10},
	{ itemName = "medusa shield", clientId = 3436, buy = 15},
	{ itemName = "vampire shield", clientId = 3434, buy = 20},
	{ itemName = "demon shield", clientId = 3420, buy = 30},
	{ itemName = "carapace shield", clientId = 14088, buy = 35},
	{ itemName = "mastermind shield", clientId = 3414, buy = 65},
	{ itemName = "rift shield", clientId = 22726, buy = 70},
	--meleewpns		
	{ itemName = "steel axe", clientId = 7773, buy = 1},
	{ itemName = "dwarven axe", clientId = 3323, buy = 2},
	{ itemName = "knight axe", clientId = 3318, buy = 4},
	{ itemName = "beastslayer axe", clientId = 3344, buy = 6},
	{ itemName = "noble axe", clientId = 7456, buy = 15},
	{ itemName = "warrior axe", clientId = 14040, buy = 10},
	{ itemName = "butcher axe", clientId = 7412, buy = 25},
	{ itemName = "furry club", clientId = 7432, buy = 1},
	{ itemName = "diamond sceptre", clientId = 7387, buy = 5},
	{ itemName = "skull staff", clientId = 3324, buy = 8},
	{ itemName = "shadow sceptre", clientId = 7451, buy = 13},
	{ itemName = "silver mace", clientId = 3312, buy = 25},
	{ itemName = "crimson sword", clientId = 7385, buy = 2},
	{ itemName = "cowtana", clientId = 21177, buy = 4},
	{ itemName = "bright sword", clientId = 3295, buy = 8},
	{ itemName = "djinn blade", clientId = 3339, buy = 15},
	{ itemName = "assassin dagger", clientId = 7404, buy = 25},
	--2handed
	{ itemName = "crystal sword", clientId = 7449, buy = 3},
	{ itemName = "haunted blade", clientId = 7407, buy = 6},
	{ itemName = "blacksteel sword", clientId = 7406, buy = 8},
	{ itemName = "mercenary sword", clientId = 7386, buy = 12},
	{ itemName = "dragon slayer", clientId = 7402, buy = 15},
	{ itemName = "headchopper", clientId = 7380, buy = 6},
	{ itemName = "titan axe", clientId = 7413, buy = 8},
	{ itemName = "angelic axe", clientId = 7436, buy = 8},
	{ itemName = "spiked squelcher", clientId = 7452, buy = 6},
	{ itemName = "orcish maul", clientId = 7392, buy = 8},
	{ itemName = "amber staff", clientId = 7426, buy = 10},
	{ itemName = "chaos mace", clientId = 7427, buy = 10},
	--distance
	{ itemName = "icicle bow", clientId = 19362, buy = 12},
	{ itemName = "silkweaver bow", clientId = 8029, buy = 15},
	{ itemName = "modified crossbow", clientId = 8021, buy = 20},
	--amulets
	--{ itemName = "onyx pendant", clientId = 22195, buy = 7},
	--boots
	{ itemName = "boh", clientId = 3079, buy = 31},
	{ itemName = "fur boots", clientId = 7457, buy = 3},
	{ itemName = "pirate boots", clientId = 5461, buy = 10},
	{ itemName = "steel boots", clientId = 3554, buy = 40},
	{ itemName = "zaoan shoes", clientId = 10386, buy = 6},
	--monk fist weapons & armor (lv<=50)
	{ itemName = "simple jo staff", clientId = 50166, buy = 1 },
	{ itemName = "jo staff", clientId = 50171, buy = 2 },
	{ itemName = "plain monk robe", clientId = 50257, buy = 1 },
	{ itemName = "monk robe", clientId = 50258, buy = 3 },
	{ itemName = "light bandana", clientId = 50194, buy = 1 },
	{ itemName = "boots of enlightenment", clientId = 50267, buy = 2 },
	{ itemName = "harmony amulet", clientId = 50195, buy = 2 },
	{ itemName = "pair of monk fists", clientId = 50181, buy = 4 },
	{ itemName = "fists of enlightenment", clientId = 50271, buy = 8 },
	{ itemName = "jade conical hat", clientId = 50193, buy = 12 },
	{ itemName = "drachaku", clientId = 10391, buy = 15 },
	{ itemName = "nunchaku", clientId = 50182, buy = 15 },
	{ itemName = "legs of enlightenment", clientId = 50269, buy = 10 },
	{ itemName = "nunchaku of enlightenment", clientId = 50273, buy = 25 },
	{ itemName = "zaoan monk robe", clientId = 50259, buy = 20 },
}
-- On buy npc shop message
npcType.onBuyItem = function(npc, player, itemId, subType, amount, ignore, inBackpacks, totalCost)
	npc:sellItem(player, itemId, amount, subType, 0, ignore, inBackpacks)
end
-- On sell npc shop message
npcType.onSellItem = function(npc, player, itemId, subtype, amount, ignore, name, totalCost)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Sold %ix %s for %i gold.", amount, name, totalCost))
end
-- On check npc shop message (look item)
npcType.onCheckItem = function(npc, player, clientId, subType)
end

local keywordHandler = KeywordHandler:new()
local npcHandler = NpcHandler:new(keywordHandler)

npcType.onThink = function(npc, interval)
	npcHandler:onThink(npc, interval)
end

npcType.onAppear = function(npc, creature)
	npcHandler:onAppear(npc, creature)
end

npcType.onDisappear = function(npc, creature)
	npcHandler:onDisappear(npc, creature)
end

npcType.onMove = function(npc, creature, fromPosition, toPosition)
	npcHandler:onMove(npc, creature, fromPosition, toPosition)
end

npcType.onSay = function(npc, creature, type, message)
	npcHandler:onSay(npc, creature, type, message)
end

npcType.onCloseChannel = function(npc, creature)
	npcHandler:onCloseChannel(npc, creature)
end
-- Dialogue keywords the NPC answers on the official server
keywordHandler:addKeyword({ "adventurers" }, StdModule.say, { npcHandler = npcHandler, text = "Welcome to the Adventurers' Guild, my friend." })
keywordHandler:addKeyword({ "adventuring" }, StdModule.say, {
	npcHandler = npcHandler,
	text = "Much of your adventuring life will be exploring and hunting monsters on your own. There are many places all over the world that are crowded with fearsome monsters and fascinating treasures. ... More often than not, it will be up to you to decide where and how to get experience and wealth in a way that suits your tastes. Explore the world, but be careful. There are things out there that pose a challenge even to experienced adventurers. ... While you are inexperienced and weak, there is a plethora of creatures that can easily kill you. So never be too bold in unknown territory! ... If you jump down a hole, be prepared to immediately climb up again. When facing enemies of unknown strength, try to fight only one at once. ... Always keep in mind that you need time and resources for your way back and that any enemy corpses you might find, could indicate you might have to face these enemies on your way back. ... Sometimes, missions suiting your experience level might lead you to dangerous, unknown parts of the world, and might require you to join forces with other adventurers. ... From time to time, certain areas of the world are also threatened by dangerous creatures, trying to invade. Usually, this will be felt throughout the world, so everyone is alerted to such an event. ... If you are close to one of these events, you might want to participate. In that case, you will need to work together with other heroes to defeat the enemy invasion. ... It takes large organised groups to reach and defeat the monsters at the remote spots where they appear. ... If you prefer less violent affairs however, there are also several seasonal events which are usually not overly violent in nature, where you can join in. ... Talk to one of the local towncriers now and then to learn what is happening in the world. Most of those events require some form of travelling though, so be prepared to see more of the world!",
})
keywordHandler:addKeyword({ "resurrected" }, StdModule.say, {
	npcHandler = npcHandler,
	text = "When you die in Tibia, you will be resurrected in the temple of the city you chose as your home. You can change your home city, and thus the point of your resurrection, in a temple in any city. ... In those temples or sometimes at special places you will find special teleporters that make you an 'inhabitant' of that particular city. That means you will be resurrected there, regardless of where you died in Tibia. ... However, this can mean a long way to travel to the site of your demise, and might strand you in a city without any money. So you'd better make sure to always have cash on your bank account! ... To prevent some of your losses in case of death, you can do another thing as well: you can acquire blessings at certain temples.",
})
keywordHandler:addKeyword({ "information" }, StdModule.say, { npcHandler = npcHandler, text = "What do you wish to know? Is it about death, the blessings, or the vocation promotion?" })
keywordHandler:addKeyword({ "promotions" }, StdModule.say, {
	npcHandler = npcHandler,
	text = "A promotion is available to premium account adventurers with some basic experience, at level 20. ... A promotion will increase your health and mana regeneration, help you lose less experience and training if you die, and will give you access to additional useful and powerful spells. ... A promotion is available from me or one of the great leaders of the nations for the cost of 20.000 gold. ... If you are prepared for your promotion, let us talk about your advancement.",
})
keywordHandler:addKeyword({ "equipment" }, StdModule.say, {
	npcHandler = npcHandler,
	text = "You become stronger in several ways, some more obvious than others. First of all, there is your equipment. Better equipment means you are harder to kill. ... Equipment can be dropped as loot by killed creatures. Stronger monsters drop better loot of course. You might get equipment as a reward from some missions, which is especially true for the most experienced adventurers. ... You can also buy equipment offered by other players in the market, accessible via the depot. Then there are your skills - when they improve, so does your chance to cope with enemies that you encounter on your travels.",
})
keywordHandler:addKeyword({ "blessings" }, StdModule.say, {
	npcHandler = npcHandler,
	text = "Blessings are something the gods bestow upon us in order to protect us. They are expensive though, and require a lot of costly travel. So it might take a while until blessings are an option for an adventurer. ... In case of death, blessings will reduce the loss of experience. The different blessings are cumulative, and add up with each other. However, blessings are spent once you die, and will have to be renewed again. ... Therefore, blessings are mainly a tool for the experienced adventurer who has a lot to lose when he dies.",
})
keywordHandler:addKeyword({ "stronger" }, StdModule.say, { npcHandler = npcHandler, text = "You become stronger in several ways, some more obvious than others. First of all, there is your equipment. Better equipment means you are harder to kill. Then there's your skill and experience, and your vocation, for example." })
keywordHandler:addKeyword({ "vocation" }, StdModule.say, { npcHandler = npcHandler, text = "Your vocation is what you chose to be - either a knight, paladin, druid or sorcerer. Each vocation has its own fighting technique and skills." })
keywordHandler:addKeyword({ "products" }, StdModule.say, {
	npcHandler = npcHandler,
	text = "Creature products come in all forms, colors and tastes. The simplest creature product is likely to be something edible. You want to carry as much food as possible, but it is probably the first thing to get rid of to carry some valuable loot. ... Other products are bought by specific alchemists, trophy hunters or curiosity collectors. Other items might play a role in certain missions, or are useful for obtaining certain items that people value. ... So you can either ask around if certain inhabitants are interested in particular creature products, or try to sell them to other heroes in the market - which you can access via your depot. ... Depots and the market itself is global, so there is no need to check another city, the market is always the same. If you are unsure if an item is worth to be kept, keep it in your depot until you learned about its worth.",
})
keywordHandler:addKeyword({ "premium" }, StdModule.say, { npcHandler = npcHandler, text = "If you have a premium account and were blessed by the gods, you can also use the training statues for some meditative combat training. This means your skills are trained while your character is logged out." })
keywordHandler:addKeyword(
	{ "leaders" },
	StdModule.say,
	{ npcHandler = npcHandler, text = "The great leaders of the world who grant a promotion to adventurers are King Tibianus in Thais, Queen Eloise of Carlin, the emperors Kruzak of Kazordoon and Rehal of Beregar, ... and on behalf of the pharaoh himself, the grand vizier Ishebad in Ankrahmun. ... Don't forget that you can get your promotion also from me if you don't like those royal ceremonies." }
)
keywordHandler:addKeyword({ "things" }, StdModule.say, { npcHandler = npcHandler, text = "For example, fighting is something you can - and will - do a lot of in your adventuring life, either for a mission or on your own, in order to become stronger. Also, fighting will get you different kinds of loot." })
keywordHandler:addKeyword({ "travel" }, StdModule.say, { npcHandler = npcHandler, text = "You may talk to Charos upstairs to change your destination city at our teleporters. But you have to know that this service is only available to new heroes, and only for a given number of times. ... Charos will tell you how often you can change your destination city." })
keywordHandler:addKeyword({ "spells" }, StdModule.say, { npcHandler = npcHandler, text = "Another way to become more powerful is to learn new spells, if your vocation uses spells. You can learn spells at certain places in each city - usually the local guild of your vocation, but that may vary from city to city." })
keywordHandler:addKeyword({ "skill" }, StdModule.say, {
	npcHandler = npcHandler,
	text = "Be careful not to die, as you lose skill points with each death! Skills increase by using them. So when you fight a creature, you will always grow a little more skilled with the weapon or magic skill that you use. ... Then there is your experience, of course. The more experience you have gained, the more life force and mana you have at your disposal. As you probably already know, you get experience through fighting things, and some missions. ... Premium accounts have two additional possibilities, as they can also use training statues and get promotions.",
})
keywordHandler:addKeyword({ "death" }, StdModule.say, {
	npcHandler = npcHandler,
	text = "Death is always a threat. When you are resurrected in the temple, you will find you might have lost quite a lot of your equipment. You might want to try to retrieve the more valuable stuff from your dead body. ... Your dead body will take a while before it decays, and can be looted - by anyone. But before you run off into danger, remember: You will need a ROPE or a shovel to reach certain spots. ... It is likely that you lost your rope when you died, so you might need to replace it. For this purpose, it might be a good idea to have stashed some basic equipment in your depot. ... This will spare you valuable time when you hurry back to your corpse. Remember that each city has its own depot! ... Another thing that you can do to prevent some of your losses in case of death, is to acquire blessings at certain temples.",
})
keywordHandler:addKeyword({ "depot" }, StdModule.say, {
	npcHandler = npcHandler,
	text = "What you stash in the depot of one city, is global, thus can be retrieved at a depot in another city. Your bank account as well as your inbox are global, and can be accessed from every city. ... Whenever you deposit or withdraw money anywhere in the world, it will be the same money balance that is changed. ... Also, through your depot, you can access the market to trade items with other players, to buy or sell items there. ... To prevent some of your losses in case of death, you might also want to acquire blessings at certain temples.",
})
keywordHandler:addKeyword({ "fasul" }, StdModule.say, { npcHandler = npcHandler, text = "Sorry but this is a matter I'm not prepared to discuss ... yet." })
keywordHandler:addKeyword({ "eremo" }, StdModule.say, { npcHandler = npcHandler, text = "It is said that he lives on a small island near the city of Edron. Maybe the people there know more about him." })
keywordHandler:addKeyword({ "loot" }, StdModule.say, {
	npcHandler = npcHandler,
	text = "The simplest loot is probably junk, but other stuff dropped by slain monsters might be worth something to one of the inhabitants; or you can sell it to some vendors. Dropped creature products often are not that heavy, so they might be worth keeping. ... Check if any dropped weapons or armor are better than what you have. Even if they're not, it might be worth keeping them to sell them to a weapon or armor vendor. ... Provided you have the capacity to carry it, that is! But don't become overconfident and forget about death! If you die, you lose part of what you carry, so you might want to stash some spare equipment at the depot.",
})
keywordHandler:addKeyword({ "work" }, StdModule.say, { npcHandler = npcHandler, text = "We always need a hand charting Tibia. Our map of the world can't be detailed enough. Talk to me if you're interested or if you already have a map and lost it." })
keywordHandler:addKeyword({ "job" }, StdModule.say, { npcHandler = npcHandler, text = "Welcome to the Adventurers' Guild, my friend." })

npcHandler:addModule(FocusModule:new(), npcConfig.name, true, true, true)

-- npcType registering the npcConfig table
npcType:register(npcConfig)
