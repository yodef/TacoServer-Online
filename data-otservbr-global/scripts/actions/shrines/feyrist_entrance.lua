local entranceShrines = {
	[15001] = { destination = Position(33430, 32278, 7), effect = CONST_ME_ICEATTACK }, -- ice shrine
	[15002] = { destination = Position(33586, 32263, 7), effect = CONST_ME_MAGIC_RED }, -- fire shrine
	[15003] = { destination = Position(33539, 32209, 7), effect = CONST_ME_SMALLPLANTS }, -- earth shrine
	[15004] = { destination = Position(33527, 32301, 4), effect = CONST_ME_ENERGYHIT }, -- energy shrine
}

local feyristEntrance = Action()

function feyristEntrance.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	local shrine = entranceShrines[item.actionid]
	if not shrine then
		return false
	end

	player:teleportTo(shrine.destination)
	player:getPosition():sendMagicEffect(shrine.effect)
	return true
end

feyristEntrance:aid(15001, 15002, 15003, 15004)
feyristEntrance:register()
