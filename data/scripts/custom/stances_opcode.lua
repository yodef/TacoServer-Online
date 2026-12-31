-- Extended Opcode 225: Active Stances / Auras / Virtues sync for OTCR Action Bar golden frames
local OPCODE_ACTIVE_STANCES = 225

local event = CreatureEvent("ActiveStancesOpcode")

function event.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE_ACTIVE_STANCES then
		return true
	end
	if StanceSystem and StanceSystem.sendActiveState then
		StanceSystem.sendActiveState(player)
	end
	return true
end

event:type("extendedopcode")
event:register()

local loginEvent = CreatureEvent("ActiveStancesOpcodeLogin")

function loginEvent.onLogin(player)
	player:registerEvent("ActiveStancesOpcode")
	return true
end

loginEvent:type("login")
loginEvent:register()
