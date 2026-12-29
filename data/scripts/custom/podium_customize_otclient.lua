-- Podium Customize UI (extended opcode 221)
-- Allows customizing Podium of Vigour (38707) and Podium of Tenacity (42367, 42368)
-- with creature/boss selection, direction, Show Podium, and Show Monster.

local OPCODE_PODIUM = 221
local PODIUM_BOSS_ID = 38707
local PODIUM_IDS = {
	[35973] = true,
	[35974] = true,
	[38707] = true,
	[42367] = true,
	[42368] = true,
}

local cachedBosses = nil
local cachedMonsters = nil

local function jsonEscape(str)
	str = tostring(str or "")
	return str:gsub("\\", "\\\\")
		:gsub('"', '\\"')
		:gsub("\r", "\\r")
		:gsub("\n", "\\n")
		:gsub("\t", "\\t")
end

local function buildCreatureLists()
	if cachedBosses and cachedMonsters then
		return
	end
	cachedBosses = {}
	cachedMonsters = {}
	local allTypes = Game.getMonsterTypes and Game.getMonsterTypes() or {}
	for name, mType in pairs(allTypes) do
		if mType and mType.outfit then
			local outfit = mType:outfit()
			if outfit and ((outfit.lookType and outfit.lookType > 0) or (outfit.lookTypeEx and outfit.lookTypeEx > 0)) then
				local entry = {
					name = name,
					raceId = (mType.raceId and mType:raceId()) or 0,
					bossRaceId = (mType.bossRaceId and mType:bossRaceId()) or 0,
					lt = outfit.lookType or 0,
					ltex = outfit.lookTypeEx or 0,
					h = outfit.lookHead or 0,
					b = outfit.lookBody or 0,
					l = outfit.lookLegs or 0,
					f = outfit.lookFeet or 0,
					a = outfit.lookAddons or 0,
				}
				local isBoss = false
				if mType.isRewardBoss and mType:isRewardBoss() then
					isBoss = true
				elseif mType.bossRaceId and mType:bossRaceId() > 0 then
					isBoss = true
				end
				if isBoss then
					table.insert(cachedBosses, entry)
				else
					local raceId = mType.raceId and mType:raceId() or 0
					if raceId > 0 then
						table.insert(cachedMonsters, entry)
					end
				end
			end
		end
	end
	local cmp = function(a, b) return a.name:lower() < b.name:lower() end
	table.sort(cachedBosses, cmp)
	table.sort(cachedMonsters, cmp)
end

local function findPodiumItem(pos, itemId)
	local tile = Tile(pos)
	if not tile then
		return nil, nil
	end
	local items = tile:getItems()
	if not items then
		return nil, nil
	end
	for _, it in ipairs(items) do
		if it and it:getId() == itemId then
			return it, tile
		end
	end
	return nil, nil
end

local function sendPodiumOpen(player, pos, itemId)
	local item = findPodiumItem(pos, itemId)
	if not item then
		player:sendCancelMessage("Podium not found.")
		return
	end
	buildCreatureLists()
	local isBoss = (itemId == PODIUM_BOSS_ID)
	local isRenown = (itemId == 35973 or itemId == 35974)
	local listJson = {}
	if isRenown then
		-- Unlocked player outfits (check common outfit lookTypes via player:hasOutfit)
		for lookType = 128, 1900 do
			if player:hasOutfit(lookType) then
				local addon = 0
				if player:hasOutfit(lookType, 3) then addon = 3
				elseif player:hasOutfit(lookType, 2) then addon = 2
				elseif player:hasOutfit(lookType, 1) then addon = 1 end
				listJson[#listJson + 1] = string.format('{"n":"Outfit %d","lt":%d,"h":95,"b":114,"l":95,"f":114,"a":%d}',
					lookType, lookType, addon)
			end
		end
	elseif isBoss then
		for _, e in ipairs(cachedBosses) do
			local bRace = e.bossRaceId or 0
			if bRace > 0 and player.getBosstiaryLevel and (tonumber(player:getBosstiaryLevel(e.name)) or 0) >= 2 then
				listJson[#listJson + 1] = string.format('{"n":"%s","lt":%d,"h":%d,"b":%d,"l":%d,"f":%d,"a":%d}',
					jsonEscape(e.name), e.lt, e.h, e.b, e.l, e.f, e.a)
			end
		end
	else
		for _, e in ipairs(cachedMonsters) do
			local mRace = e.raceId or 0
			if mRace > 0 and player.isMonsterBestiaryUnlocked and player:isMonsterBestiaryUnlocked(mRace) then
				listJson[#listJson + 1] = string.format('{"n":"%s","lt":%d,"h":%d,"b":%d,"l":%d,"f":%d,"a":%d}',
					jsonEscape(e.name), e.lt, e.h, e.b, e.l, e.f, e.a)
			end
		end
	end

	local podiumVisible = tonumber(item:getCustomAttribute("PodiumVisible"))
	if podiumVisible == nil then podiumVisible = 1 end
	local monsterVisible = tonumber(item:getCustomAttribute("MonsterVisible"))
	if monsterVisible == nil then monsterVisible = 1 end
	local direction = tonumber(item:getCustomAttribute("LookDirection")) or 2
	local lookType = tonumber(item:getCustomAttribute("LookType")) or 0
	local curName = tostring(item:getCustomAttribute("TacoPodiumName") or "")

	local payload = string.format(
		'{"action":"open","x":%d,"y":%d,"z":%d,"itemId":%d,"isBoss":%s,"pv":%d,"mv":%d,"dir":%d,"lt":%d,"cur":"%s","list":[%s]}',
		pos.x, pos.y, pos.z, itemId,
		isBoss and "true" or "false",
		podiumVisible, monsterVisible, direction, lookType,
		jsonEscape(curName),
		table.concat(listJson, ",")
	)
	player:sendExtendedOpcode(OPCODE_PODIUM, payload)
end

local function applyPodium(player, pos, itemId, podiumVisible, monsterVisible, direction, monsterName)
	local item = findPodiumItem(pos, itemId)
	if not item then
		player:sendCancelMessage("Podium not found.")
		return
	end
	if player:getPosition():getDistance(pos) > 3 then
		player:sendCancelMessage("You need to stand closer to the podium.")
		return
	end

	podiumVisible = (tonumber(podiumVisible) == 1) and 1 or 0
	monsterVisible = (tonumber(monsterVisible) == 1) and 1 or 0
	direction = math.max(0, math.min(3, tonumber(direction) or 2))

	item:setCustomAttribute("PodiumVisible", podiumVisible)
	item:setCustomAttribute("MonsterVisible", monsterVisible)
	item:setCustomAttribute("LookDirection", direction)

	local baseName = ItemType(itemId):getName()
	if monsterVisible == 1 and monsterName and monsterName ~= "" then
		local mType = MonsterType(monsterName)
		if mType then
			local outfit = mType:outfit()
			if outfit then
				local ltEx = outfit.lookTypeEx or 0
				local lt = outfit.lookType or 0
				if ltEx == 35105 then
					ltEx = 39003
				end
				item:setCustomAttribute("LookTypeEx", ltEx)
				item:setCustomAttribute("LookType", lt)
				item:setCustomAttribute("LookHead", outfit.lookHead or 0)
				item:setCustomAttribute("LookBody", outfit.lookBody or 0)
				item:setCustomAttribute("LookLegs", outfit.lookLegs or 0)
				item:setCustomAttribute("LookFeet", outfit.lookFeet or 0)
				item:setCustomAttribute("LookAddons", outfit.lookAddons or 0)
			end
			item:setCustomAttribute("TacoPodiumName", mType:getName())
			item:setAttribute(ITEM_ATTRIBUTE_NAME, baseName .. " displaying " .. mType:getName())
		end
	else
		item:removeCustomAttribute("LookType")
		item:removeCustomAttribute("LookTypeEx")
		item:removeCustomAttribute("TacoPodiumName")
		item:removeAttribute(ITEM_ATTRIBUTE_NAME)
	end

	-- Force RemoveTileItem + AddTileItem so nearby clients re-render podium attributes
	local cloned = item:clone()
	if cloned then
		item:remove()
		cloned:moveTo(pos)
	else
		item:transform(itemId)
	end
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Podium updated.")
	player:sendExtendedOpcode(OPCODE_PODIUM, '{"action":"ok"}')
end

local podiumOpcode = CreatureEvent("TacoPodiumOpcode")

function podiumOpcode.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE_PODIUM or not player or not buffer then
		return
	end
	local parts = {}
	for part in string.gmatch(buffer, "[^|]+") do
		table.insert(parts, part)
	end
	local action = parts[1]
	if action == "open" then
		local pos = Position(tonumber(parts[2]) or 0, tonumber(parts[3]) or 0, tonumber(parts[4]) or 0)
		local itemId = tonumber(parts[5]) or 0
		if PODIUM_IDS[itemId] then
			sendPodiumOpen(player, pos, itemId)
		end
	elseif action == "apply" then
		local pos = Position(tonumber(parts[2]) or 0, tonumber(parts[3]) or 0, tonumber(parts[4]) or 0)
		local itemId = tonumber(parts[5]) or 0
		if PODIUM_IDS[itemId] then
			applyPodium(player, pos, itemId, parts[6], parts[7], parts[8], parts[9] or "")
		end
	end
end

podiumOpcode:type("extendedopcode")
podiumOpcode:register()

local podiumLogin = CreatureEvent("TacoPodiumLogin")

function podiumLogin.onLogin(player)
	player:registerEvent("TacoPodiumOpcode")
	return true
end

podiumLogin:register()
