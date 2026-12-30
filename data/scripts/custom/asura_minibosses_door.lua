-- Asura Palace Trio Minibosses Door
-- Door: {x = 32947, y = 32679, z = 2}
-- Player dest: {x = 32946, y = 32679, z = 2}
-- Boss spawn: {x = 32941, y = 32679, z = 2}
-- Exit is via rope from inside the room.

local DOOR_POS = Position(32947, 32679, 2)
local PLAYER_DEST = Position(32946, 32679, 2)
local BOSS_SPAWN = Position(32941, 32679, 2)
local ROOM_FROM = Position(32934, 32673, 2)
local ROOM_TO = Position(32946, 32685, 2)
local MIN_LEVEL = 100
local COOLDOWN_SECONDS = 20 * 3600

local BOSSES = {
	{ name = "The Moonlight Aster", raceId = 2236, kvKey = "taco.asura_cd_moonlight_aster" },
	{ name = "The Flaming Orchid", raceId = 1136, kvKey = "taco.asura_cd_flaming_orchid" },
	{ name = "The Winter Bloom", raceId = 2237, kvKey = "taco.asura_cd_winter_bloom" },
}

local BOSS_NAMES_LOWER = {
	["the moonlight aster"] = true,
	["the flaming orchid"] = true,
	["the winter bloom"] = true,
}

local function isAnyPlayerInRoom()
	local spectators = Game.getSpectators(BOSS_SPAWN, false, true, 12, 12, 12, 12)
	for _, spec in ipairs(spectators) do
		if spec:isPlayer() and spec:getPosition():isInRange(ROOM_FROM, ROOM_TO) then
			return true
		end
	end
	return false
end

local function clearRoomMinibosses()
	local spectators = Game.getSpectators(BOSS_SPAWN, false, false, 12, 12, 12, 12)
	for _, spec in ipairs(spectators) do
		if spec:isMonster() and BOSS_NAMES_LOWER[spec:getName():lower()] then
			spec:remove()
		end
	end
end

local asuraTrioDoor = Action()

function asuraTrioDoor.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if not player then
		return true
	end

	-- Only enter from outside (exit is via rope inside)
	if player:getPosition().x < DOOR_POS.x then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Use a rope to leave the room.")
		return true
	end

	-- 1. Minimum level 100
	if player:getLevel() < MIN_LEVEL then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
			string.format("You need at least level %d to enter this room.", MIN_LEVEL))
		return true
	end

	-- 3. Block if any player is already inside
	if isAnyPlayerInRoom() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Someone is already fighting the minibosses inside.")
		return true
	end

	-- 4. Check cooldown for all 3 minibosses
	local now = os.time()
	local bossCdKv = player:kv():scoped("boss.cooldown")
	local maxRemaining = 0
	for _, boss in ipairs(BOSSES) do
		local kvCd = tonumber(player:kv():get(boss.kvKey)) or 0
		local nativeCd = tonumber(bossCdKv:get(tostring(boss.raceId))) or 0
		local cd = math.max(kvCd, nativeCd)
		if now < cd then
			local rem = cd - now
			if rem > maxRemaining then
				maxRemaining = rem
			end
		end
	end
	if maxRemaining > 0 then
		local hours = math.floor(maxRemaining / 3600)
		local mins = math.floor((maxRemaining % 3600) / 60)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
			string.format("You are still on cooldown for the Asura Palace minibosses (%dh %dm remaining).", hours, mins))
		return true
	end

	-- 5. Remove any leftover minibosses (no players are inside) and start fresh
	clearRoomMinibosses()

	-- Teleport player & spawn all 3 minibosses
	player:teleportTo(PLAYER_DEST)
	player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)

	local expireAt = now + COOLDOWN_SECONDS
	for _, boss in ipairs(BOSSES) do
		Game.createMonster(boss.name, BOSS_SPAWN, false, true)
		player:kv():set(boss.kvKey, expireAt)
		bossCdKv:set(tostring(boss.raceId), expireAt)
	end
	BOSS_SPAWN:sendMagicEffect(CONST_ME_MORTAREA)

	if player.sendBosstiaryCooldownTimer then
		player:sendBosstiaryCooldownTimer()
	end

	player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
		"The Moonlight Aster, The Flaming Orchid and The Winter Bloom have appeared!")
	return true
end

asuraTrioDoor:position(DOOR_POS)
asuraTrioDoor:register()
