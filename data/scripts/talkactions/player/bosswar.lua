local bWPts = TalkAction("!bosswar")

local DIFF_BY_NAME = {
	easy = { id = 0, label = "EASY" },
	medium = { id = 1, label = "MEDIUM" },
	hard = { id = 2, label = "HARD" },
	inferno = { id = 3, label = "INFERNO" },
	nightmare = { id = 4, label = "NIGHTMARE" },
	deathmatch = { id = 5, label = "DEATHMATCH" },
}

function bWPts.onSay(player, words, param)
	param = (param or ""):lower():match("^%s*(.-)%s*$")
	local bossWarPts = player:getStorageValue(15052)
	if not bossWarPts or bossWarPts < 0 then
		bossWarPts = 0
	end

	-- No parameter: open the Boss War UI in OTClient Redemption
	if param == "" then
		if BossWarOtc and BossWarOtc.sendState then
			BossWarOtc.sendState(player, true, "", "info")
			return true
		end
	end

	-- SET DIFFICULTY LEVEL
	local chosen = DIFF_BY_NAME[param]
	if chosen then
		if chosen.id == 5 then
			player:say("Boss War Arena mode set to: " .. chosen.label, TALKTYPE_MONSTER_SAY)
		else
			player:say("Boss War Arena difficulty level set to: " .. chosen.label, TALKTYPE_MONSTER_SAY)
		end
		player:setStorageValue(15054, chosen.id)
		if BossWarOtc and BossWarOtc.sendState then
			BossWarOtc.sendState(player, false, "Difficulty set to " .. chosen.label .. ".", "success")
		end
	elseif param == "points" then
		if bossWarPts >= 3000 then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You have %d Boss War points! You can now claim the MAXIMUM REWARD (15 Surprise Cubes, 30 Surprise Boxes + Bonus EXP) at the Boss War Chest!", bossWarPts))
		elseif bossWarPts >= 300 then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You have %d Boss War points. You can now receive Surprise Cubes from the chest! (3,000 pts for Max Reward)", bossWarPts))
		elseif bossWarPts >= 1 then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You have %d Boss War points. (300+ pts for Surprise Cubes, 3,000 pts for Max Reward)", bossWarPts))
		else
			player:getPosition():sendMagicEffect(CONST_ME_POFF)
			player:sendCancelMessage("You do not have Boss War points. Go to the Arena and fight some Bosses to earn points. Use '!bosswar' to open the Boss War panel.")
		end
	elseif param == "levels" then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
			"EASY: 4 minor bosses (1 every 2 min). Cost: 1x Platinum Token.\n" ..
			"MEDIUM: 3 minor bosses (every 2 min) + 1 major boss (min 5). Cost: 1x Bronze Epic Key.\n" ..
			"HARD: Wave 1: 2 minor; Wave 2 (3 min): 2 minor + 1 major. Cost: 1x Silver Epic Key.\n" ..
			"INFERNO: 3 minor + 2 major bosses at once. Cost: 1x Golden Epic Key.\n" ..
			"NIGHTMARE: 4 minor + 3 major bosses at once. Cost: 1x Platinum Epic Key.\n" ..
			"DEATHMATCH: 8 minor bosses in waves + 1 major boss (min 5). Cost: 5x Platinum Tokens."
		)
	else
		if BossWarOtc and BossWarOtc.sendState then
			BossWarOtc.sendState(player, true, "", "info")
		else
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
				"How to use BOSS WAR COMMAND?\n" ..
				"- Open Boss War Panel: '!bosswar'\n" ..
				"- Check your Boss War points: '!bosswar points'\n" ..
				"- Check available difficulty levels: '!bosswar levels'\n" ..
				"- Change difficulty: '!bosswar easy|medium|hard|inferno|nightmare|deathmatch'"
			)
		end
	end

	return true
end

bWPts:separator(" ")
bWPts:groupType("normal")
bWPts:register()
