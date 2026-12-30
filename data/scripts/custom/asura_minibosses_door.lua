-- Asura Palace Trio Minibosses Door
-- Using the door at {x = 32947, y = 32679, z = 2} teleports the player to {x = 32946, y = 32679, z = 2}
-- and spawns all 3 minibosses at {x = 32941, y = 32679, z = 2}.

local DOOR_POS = Position(32947, 32679, 2)
local PLAYER_DEST = Position(32946, 32679, 2)
local BOSS_SPAWN = Position(32941, 32679, 2)
local COOLDOWN_SECONDS = 20 * 3600
local COOLDOWN_KV = "taco.asura_trio_cooldown"

local BOSSES = {
	"The Moonlight Aster",
	"The Flaming Orchid",
	"The Winter Bloom",
}

local function anyBossAliveNear(pos)
	local spectators = Game.getSpectators(pos, false, false, 12, 12, 12, 12)
	for _, spec in ipairs(spectators) do
		if spec:isMonster() then
			local n = spec:getName():lower()
			if n == "the moonlight aster" or n == "the flaming orchid" or n == "the winter bloom" then
				return true
			end
		end
	end
	return false
end

local asuraTrioDoor = Action()

function asuraTrioDoor.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if not player then
		return true
	end

	-- If already inside (west of the door), allow exiting back out
	if player:getPosition().x < DOOR_POS.x then
		player:teleportTo(Position(32948, 32679, 2))
		player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
		return true
	end

	local alive = anyBossAliveNear(BOSS_SPAWN)
	local now = os.time()
	local cd = player:kv():get(COOLDOWN_KV) or 0

	if not alive and now < cd then
		local remaining = cd - now
		local hours = math.floor(remaining / 3600)
		local mins = math.floor((remaining % 3600) / 60)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
			string.format("You must wait %dh %dm before challenging the Asura Palace minibosses again.", hours, mins))
		return true
	end

	player:teleportTo(PLAYER_DEST)
	player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)

	if not alive then
		for _, bossName in ipairs(BOSSES) do
			Game.createMonster(bossName, BOSS_SPAWN, false, true)
		end
		BOSS_SPAWN:sendMagicEffect(CONST_ME_MORTAREA)
		player:kv():set(COOLDOWN_KV, now + COOLDOWN_SECONDS)
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
			"The Moonlight Aster, The Flaming Orchid and The Winter Bloom have appeared!")
	else
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
			"The Asura Palace minibosses are already active in the room.")
	end

	return true
end

asuraTrioDoor:position(DOOR_POS)
asuraTrioDoor:register()
