local OPCODE_FORGE_CONVERT = 218

local forgeConvertOpcode = CreatureEvent("ForgeConvertExtendedOpcode")

function forgeConvertOpcode.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE_FORGE_CONVERT or buffer ~= "sliver2core" then
		return
	end

	local cost = 50
	if configKeys and configKeys.FORGE_CORE_COST then
		local configured = configManager.getNumber(configKeys.FORGE_CORE_COST)
		if configured and configured > 0 then
			cost = configured
		end
	end

	local slivers = player:getItemCount(ITEM_FORGE_SLIVER)
	if slivers < cost then
		player:sendCancelMessage(string.format("You need %d slivers to create an exalted core.", cost))
		return
	end

	if not player:removeItem(ITEM_FORGE_SLIVER, cost) then
		player:sendCancelMessage("Could not remove slivers from your inventory.")
		return
	end

	local core = player:addItem(ITEM_FORGE_CORE, 1)
	if not core then
		player:addItem(ITEM_FORGE_SLIVER, cost)
		player:sendCancelMessage("You do not have enough room or capacity for an exalted core.")
		return
	end

	local newSlivers = player:getItemCount(ITEM_FORGE_SLIVER)
	local newCores = player:getItemCount(ITEM_FORGE_CORE)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You converted %d slivers into 1 exalted core.", cost))
	player:sendExtendedOpcode(OPCODE_FORGE_CONVERT, string.format("ok:%d:%d", newSlivers, newCores))
end

forgeConvertOpcode:register()

local forgeConvertLogin = CreatureEvent("ForgeConvertLogin")

function forgeConvertLogin.onLogin(player)
	player:registerEvent("ForgeConvertExtendedOpcode")
	return true
end

forgeConvertLogin:register()
