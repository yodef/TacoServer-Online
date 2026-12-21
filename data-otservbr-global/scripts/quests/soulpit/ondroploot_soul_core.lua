local callback = EventCallback("MonsterOnDropLootSoulCore")

local function resolveMonsterSoulCoreId(monsterName)
	if SoulPit and SoulPit.SoulCoresConfiguration and SoulPit.SoulCoresConfiguration.monsterVariationsSoulCore then
		local mapped = SoulPit.SoulCoresConfiguration.monsterVariationsSoulCore[monsterName]
		if mapped then
			local id = getItemIdByName(mapped)
			if id and id > 0 then
				return id
			end
		end
	end
	local id = getItemIdByName(string.format("%s soul core", monsterName:lower()))
	if id and id > 0 then
		return id
	end
	return nil
end

local function resolveCategorySoulCoreId(mType)
	local race = mType:Bestiaryrace()
	local monstersInCategory = Game.getMonstersByBestiaryCategory(race)
	if not monstersInCategory or #monstersInCategory == 0 then
		return nil
	end
	for _ = 1, 5 do
		local randomMonster = monstersInCategory[math.random(#monstersInCategory)]
		if randomMonster then
			local id = resolveMonsterSoulCoreId(randomMonster:name())
			if id then
				return id
			end
		end
	end
	return nil
end

function callback.monsterOnDropLoot(monster, corpse)
	if not monster or not corpse then
		return
	end

	local player = Player(corpse:getCorpseOwner())
	if not player or not player:canReceiveLoot() then
		return
	end

	local mType = monster:getType()
	if not mType or mType:isRewardBoss() then
		return
	end

	local cfg = SoulPit and SoulPit.SoulCoresConfiguration
	if not cfg then
		return
	end

	local stack = monster:getForgeStack() or 0
	local isMapFiendish = monster:getMonsterForgeClassification() == FORGE_FIENDISH_MONSTER
	local isFiendish = isMapFiendish or stack >= 15
	local isHighInfluenced = (not isFiendish) and stack >= 6 and stack < 15

	if not isFiendish and not isHighInfluenced then
		return
	end

	local mid = monster:getId()
	local isFiendishLeader = isFiendish and (
		(EchoRaids and EchoRaids.fiendishLeaders and EchoRaids.fiendishLeaders[mid] == true)
		or monster:getSkull() == SKULL_BLACK
	)

	local lootTable = {}
	local dropCoreChance = cfg.chanceToDropSoulCore or 15
	local sameMonsterChance = cfg.chanceToGetSameMonsterSoulCore or 50

	if isFiendishLeader then
		dropCoreChance = cfg.chanceToDropSoulCoreFiendishLeader or 50
		sameMonsterChance = 100 -- Leader always prefers the exact monster's Soul Core
	elseif isHighInfluenced then
		dropCoreChance = cfg.chanceToDropSoulCoreHighInfluenced or 5
		sameMonsterChance = 100
	end

	if math.random(100) <= dropCoreChance then
		local soulCoreId = nil
		if math.random(100) <= sameMonsterChance then
			soulCoreId = resolveMonsterSoulCoreId(monster:getName())
		end
		if not soulCoreId then
			soulCoreId = resolveCategorySoulCoreId(mType)
		end
		if soulCoreId then
			lootTable[soulCoreId] = { count = 1 }
			logger.debug("[monsterOnDropLoot.MonsterOnDropLootSoulCore] {} dropped {} for {}.", monster:getName(), ItemType(soulCoreId):getName(), player:getName())
		end
	end

	if isFiendish and math.random(100) <= (cfg.chanceToDropSoulPrism or 10) then
		local soulPrismId = getItemIdByName("soul prism")
		if soulPrismId and soulPrismId > 0 then
			lootTable[soulPrismId] = { count = 1 }
			logger.debug("[monsterOnDropLoot.MonsterOnDropLootSoulCore] {} dropped {} for {}.", monster:getName(), ItemType(soulPrismId):getName(), player:getName())
		end
	end

	if next(lootTable) then
		corpse:addLoot(mType:generateLootRoll({}, lootTable, player))
	end
end

callback:register()
