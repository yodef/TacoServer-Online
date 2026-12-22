dofile(CORE_DIRECTORY .. "/scripts/lib/rebirth_lib.lua")

local rebirthTalk = TalkAction("!rebirth", "/rebirth")

function rebirthTalk.onSay(player, words, param)
	if TacoHub and TacoHub.isOtcPlayer and TacoHub.isOtcPlayer(player) then
		TacoHub.sendTab(player, "rebirth", true)
		return true
	end
	local cfg = RebirthSystem.Config
	local rb = player:getRebirths()
	local nextRb = rb + 1
	local lvl = player:getLevel()
	local canRebirth = lvl >= cfg.requiredLevel

	local msg = string.format(
		"=== REBIRTH SYSTEM ===\n\n" ..
		"Current Rebirths: %d\n" ..
		"Current Level: %d / %d required\n\n" ..
		"Your Current Bonuses:\n%s\n\n" ..
		"Next Rebirth (#%d) Bonuses:\n%s\n\n" ..
		"What happens when you Rebirth:\n" ..
		"- Your level resets to %d (HP/Mana/Cap reset to lvl %d base).\n" ..
		"- Your Skills, Magic Level, Quests, Charms & Tasks are KEPT.\n" ..
		"- All equipped gear is sent safely to your Depot Inbox.\n" ..
		"- You will be disconnected briefly; log back in to continue!\n",
		rb,
		lvl, cfg.requiredLevel,
		rb > 0 and RebirthSystem.getBonusSummary(rb) or "None yet.",
		nextRb,
		RebirthSystem.getBonusSummary(nextRb),
		cfg.resetLevel, cfg.resetLevel
	)

	local window = ModalWindow({
		title = "Rebirth System",
		message = msg,
	})

	if canRebirth then
		window:addButton("Rebirth Now", function(p)
			local ok, err = p:performRebirth()
			if not ok and err then
				p:sendTextMessage(MESSAGE_STATUS, err)
				p:getPosition():sendMagicEffect(CONST_ME_POFF)
			end
			return true
		end)
		window:addButton("Cancel")
		window:setDefaultEnterButton(1) -- Default to Cancel so nobody clicks accidentally
		window:setDefaultEscapeButton(1)
	else
		window:addButton("Close")
		window:setDefaultEnterButton(0)
		window:setDefaultEscapeButton(0)
	end

	window:sendToPlayer(player)
	return true
end

rebirthTalk:separator(" ")
rebirthTalk:groupType("normal")
rebirthTalk:register()

local topRebirthTalk = TalkAction("!toprebirth", "/toprebirth")

function topRebirthTalk.onSay(player, words, param)
	if TacoHub and TacoHub.isOtcPlayer and TacoHub.isOtcPlayer(player) then
		TacoHub.sendTab(player, "rebirth", true)
		return true
	end
	local resultId = db.storeQuery(
		"SELECT `name`, `rebirths`, `level` FROM `players` WHERE `group_id` < 4 AND `account_id` != 1 AND `deletion` = 0 ORDER BY `rebirths` DESC, `level` DESC, `experience` DESC LIMIT 10;"
	)

	local lines = { "=== TOP 10 REBIRTHS ===" }
	local rank = 0
	if resultId then
		repeat
			rank = rank + 1
			local name = Result.getString(resultId, "name")
			local rb = Result.getNumber(resultId, "rebirths")
			local lvl = Result.getNumber(resultId, "level")
			table.insert(lines, string.format("#%d %s - Rebirths: %d (Level %d)", rank, name, rb, lvl))
		until not Result.next(resultId)
		Result.free(resultId)
	end

	if rank == 0 then
		table.insert(lines, "No players ranked yet.")
	end

	player:showTextDialog(2815, table.concat(lines, "\n"))
	return true
end

topRebirthTalk:separator(" ")
topRebirthTalk:groupType("normal")
topRebirthTalk:register()
