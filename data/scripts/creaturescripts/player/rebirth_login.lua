dofile(CORE_DIRECTORY .. "/scripts/lib/rebirth_lib.lua")

local rebirthLogin = CreatureEvent("RebirthLogin")
rebirthLogin:type("login")

function rebirthLogin.onLogin(player)
	player:registerEvent("RebirthAdvance")

	local storageRb = tonumber(player:getStorageValue(RebirthSystem.STORAGE_COUNT)) or 0
	if storageRb < 0 then
		storageRb = 0
	end

	local dbRb = 0
	local resultId = db.storeQuery(string.format("SELECT `rebirths` FROM `players` WHERE `id` = %d LIMIT 1;", player:getGuid()))
	if resultId then
		dbRb = tonumber(Result.getNumber(resultId, "rebirths")) or 0
		Result.free(resultId)
	end

	local finalRb = math.max(storageRb, dbRb)
	if finalRb ~= storageRb or finalRb ~= dbRb then
		player:setRebirths(finalRb)
	end

	player:syncRebirthBonuses()

	if finalRb > 0 then
		player:sendTextMessage(
			MESSAGE_LOOK,
			string.format("[Rebirth #%d] Active bonuses: %s", finalRb, RebirthSystem.getBonusSummary(finalRb))
		)
	end

	return true
end

rebirthLogin:register()

local rebirthAdvance = CreatureEvent("RebirthAdvance")
rebirthAdvance:type("advance")

function rebirthAdvance.onAdvance(player, skill, oldLevel, newLevel)
	if skill ~= SKILL_LEVEL then
		return true
	end

	local rb = player:getRebirths()
	if rb <= 0 then
		return true
	end

	player:syncRebirthBonuses()

	if oldLevel < 51 and newLevel >= 51 then
		local bonusPts = rb * RebirthSystem.Config.wheelPointsPerRebirth
		player:sendTextMessage(
			MESSAGE_EVENT_ADVANCE,
			string.format("[Rebirth #%d] You reached level 51! Your +%d bonus Wheel of Destiny promotion points are now unlocked!", rb, bonusPts)
		)
		player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	end

	return true
end

rebirthAdvance:register()
