dofile(CORE_DIRECTORY .. "/scripts/spells/support/stances_lib.lua")

local stanceInfo = TalkAction("!stance", "/stance")

function stanceInfo.onSay(player, words, param)
	local current = StanceSystem.getActiveStance(player)
	local aura = StanceSystem.getActiveAura(player)

	if not current and not aura then
		player:sendTextMessage(MESSAGE_LOOK, "You currently have NO active stance (Neutral).")
		return false
	end

	if current then
		local def = StanceSystem.Definitions[current]
		if def then
			player:sendTextMessage(MESSAGE_LOOK, string.format("Active Stance: %s (%s).", def.name, def.desc))
		end
	end

	if aura then
		local auraDef = StanceSystem.AuraDefinitions[aura]
		if auraDef then
			player:sendTextMessage(MESSAGE_LOOK, string.format("Active Aura: %s (%s).", auraDef.name, auraDef.desc))
		end
	end
	return false
end

stanceInfo:separator(" ")
stanceInfo:groupType("normal")
stanceInfo:register()
