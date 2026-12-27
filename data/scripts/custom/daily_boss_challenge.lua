-- TacoServer Daily Boss Challenge (Shared across Classic & Rebirth)
-- Selects 3 daily bosses (Easy/Mid, Hard, Endgame) rotating automatically at midnight.
-- Each character can claim each tier's reward once per day + a Full-Clear bonus for all 3!

DailyBossChallenge = DailyBossChallenge or {}

DailyBossChallenge.Storages = {
	easy = 65620,
	hard = 65621,
	endgame = 65622,
	fullClear = 65623,
}

DailyBossChallenge.Tiers = {
	{
		key = "easy",
		label = "Easy / Mid",
		storage = 65620,
		htp = 150,
		dusts = 10,
		items = {
			{ id = 22722, count = 20, name = "copper tokens" },
		},
		bosses = {
			"Scarlett Etzel",
			"Drume",
			"Grand Master Oberon",
			"Faceless Bane",
			"Urmahlullu the Weakened",
			"Timira the Many-Headed",
			"Brokul",
			"Kroazur",
		},
	},
	{
		key = "hard",
		label = "Hard",
		storage = 65621,
		htp = 350,
		dusts = 20,
		items = {
			{ id = 22516, count = 10, name = "silver tokens" },
			{ id = 23488, count = 1, name = "surprise cube" },
		},
		bosses = {
			"Ratmiral Blackwhiskers",
			"King Zelos",
			"The Nightmare Beast",
			"The Brainstealer",
			"Magma Bubble",
			"The Monster",
			"Tentugly's Head",
			"Ahau",
			"Mitmah Vanguard",
		},
	},
	{
		key = "endgame",
		label = "Endgame",
		storage = 65622,
		htp = 700,
		dusts = 35,
		items = {
			{ id = 22721, count = 5, name = "gold tokens" },
			{ id = 23488, count = 2, name = "surprise cubes" },
		},
		bosses = {
			"Goshnar's Malice",
			"Goshnar's Hatred",
			"Goshnar's Spite",
			"Goshnar's Cruelty",
			"Goshnar's Greed",
			"Goshnar's Megalomania",
			"The Primal Menace",
			"Murcion",
			"Chagorz",
			"Vemiath",
			"Ichgahal",
			"Bakragore",
		},
	},
}

DailyBossChallenge.FullClearBonus = {
	htp = 500,
	imbuementScrollMinId = 51444,
	imbuementScrollMaxId = 51467,
}

DailyBossChallenge.currentDay = DailyBossChallenge.currentDay or 0
DailyBossChallenge.activeByKey = DailyBossChallenge.activeByKey or {}
DailyBossChallenge.activeBossMap = DailyBossChallenge.activeBossMap or {}
DailyBossChallenge.manualOffset = DailyBossChallenge.manualOffset or 0

local function getTodayInt()
	return tonumber(os.date("%Y%m%d")) or 20260101
end

local function deterministicIndex(seed, poolSize)
	if poolSize <= 1 then
		return 1
	end
	local h = ((seed * 1103515245 + 12345) % 2147483647)
	return (h % poolSize) + 1
end

local function syncTaskBoardBalances(player)
	local tb = rawget(_G, "Taskboard")
	if type(tb) == "table" and tb.wire and tb.state and type(tb.wire.sendBalances) == "function" then
		pcall(function()
			local st = tb.state.load(player)
			tb.wire.sendBalances(player, st)
		end)
	end
end

local function addItemToInbox(player, itemId, count)
	local inbox = player:getInbox()
	if not inbox or count <= 0 then
		return false
	end
	local it = ItemType(itemId)
	if it and it:isStackable() then
		return inbox:addItem(itemId, count, INDEX_WHEREEVER, FLAG_NOLIMIT) ~= nil
	end
	for _ = 1, count do
		inbox:addItem(itemId, 1, INDEX_WHEREEVER, FLAG_NOLIMIT)
	end
	return true
end

function DailyBossChallenge.refresh(shouldBroadcast, forceRandom)
	local today = getTodayInt()
	if not forceRandom and DailyBossChallenge.currentDay == today and next(DailyBossChallenge.activeByKey) then
		return
	end

	if forceRandom then
		DailyBossChallenge.manualOffset = (DailyBossChallenge.manualOffset or 0) + math.random(1, 999)
	end

	DailyBossChallenge.currentDay = today
	DailyBossChallenge.activeByKey = {}
	DailyBossChallenge.activeBossMap = {}

	for idx, tier in ipairs(DailyBossChallenge.Tiers) do
		local seed = (today * 31) + (idx * 997) + (DailyBossChallenge.manualOffset * 17)
		local pickIdx = deterministicIndex(seed, #tier.bosses)
		local bossName = tier.bosses[pickIdx]
		DailyBossChallenge.activeByKey[tier.key] = bossName
		DailyBossChallenge.activeBossMap[bossName:lower()] = tier
	end

	if shouldBroadcast then
		Game.broadcastMessage(
			string.format(
				"[Daily Boss Challenge] Today's targets: [Easy] %s | [Hard] %s | [Endgame] %s. Type !dailyboss for rewards!",
				DailyBossChallenge.activeByKey.easy or "-",
				DailyBossChallenge.activeByKey.hard or "-",
				DailyBossChallenge.activeByKey.endgame or "-"
			),
			MESSAGE_EVENT_ADVANCE
		)
	end
end

DailyBossChallenge.refresh(false, false)

-- =============================================================================
-- 1. GLOBAL EVENT: CHECK MIDNIGHT ROLLOVER EVERY MINUTE
-- =============================================================================
local rolloverEvent = GlobalEvent("DailyBossChallengeRollover")

function rolloverEvent.onThink(interval)
	if getTodayInt() ~= DailyBossChallenge.currentDay then
		DailyBossChallenge.manualOffset = 0
		DailyBossChallenge.refresh(true, false)
	end
	return true
end

rolloverEvent:interval(60 * 1000)
rolloverEvent:register()

-- =============================================================================
-- 2. KILL EVENT: AWARD TIER REWARD & FULL-CLEAR BONUS
-- =============================================================================
local dailyBossKill = CreatureEvent("DailyBossChallengeKill")
dailyBossKill:type("kill")

local function awardTierForPlayer(p, targetName, tier, today)
	if not p or not p:isPlayer() then
		return
	end
	if p:getStorageValue(tier.storage) == today then
		return
	end

	-- Mark tier completed for today
	p:setStorageValue(tier.storage, today)

	-- Award HTP
	if tier.htp and tier.htp > 0 then
		p:addTaskHuntingPoints(tier.htp)
	end

	-- Award Forge Dusts (respecting dust cap)
	local dustAdded = 0
	if tier.dusts and tier.dusts > 0 then
		local cur = p:getForgeDusts()
		local cap = p:getForgeDustLevel()
		dustAdded = math.max(0, math.min(tier.dusts, cap - cur))
		if dustAdded > 0 then
			p:addForgeDusts(dustAdded)
		end
	end

	-- Award items to Depot Inbox
	local itemParts = {}
	for _, reward in ipairs(tier.items or {}) do
		addItemToInbox(p, reward.id, reward.count)
		table.insert(itemParts, string.format("%dx %s", reward.count, reward.name))
	end

	syncTaskBoardBalances(p)

	local pos = p:getPosition()
	pos:sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	pos:sendMagicEffect(CONST_ME_HOLYAREA)

	p:sendTextMessage(
		MESSAGE_EVENT_ADVANCE,
		string.format(
			"[Daily Boss - %s] Completed %s! Reward: +%d HTP, +%d Dusts, %s (sent to Inbox).",
			tier.label,
			targetName,
			tier.htp,
			dustAdded,
			table.concat(itemParts, ", ")
		)
	)

	-- Check Full-Clear Bonus (all 3 tiers completed today)
	local allDone = true
	for _, t in ipairs(DailyBossChallenge.Tiers) do
		if p:getStorageValue(t.storage) ~= today then
			allDone = false
			break
		end
	end

	if allDone and p:getStorageValue(DailyBossChallenge.Storages.fullClear) ~= today then
		p:setStorageValue(DailyBossChallenge.Storages.fullClear, today)
		local fc = DailyBossChallenge.FullClearBonus
		p:addTaskHuntingPoints(fc.htp)
		syncTaskBoardBalances(p)

		local scrollId = math.random(fc.imbuementScrollMinId, fc.imbuementScrollMaxId)
		addItemToInbox(p, scrollId, 1)
		local it = ItemType(scrollId)
		local scrollName = it and it:getName() or "powerful imbuement scroll"

		pos:sendMagicEffect(CONST_ME_SPARKLING)
		p:sendTextMessage(
			MESSAGE_EVENT_ADVANCE,
			string.format(
				"[Daily Boss FULL CLEAR!] You completed all 3 Daily Bosses! Bonus: +%d HTP and 1x %s (sent to Inbox)!",
				fc.htp,
				scrollName
			)
		)
	end
end

function dailyBossKill.onKill(player, target, lastHit)
	if not player or not target or not target:isMonster() then
		return true
	end

	if target:getMaster() ~= nil then
		return true
	end

	DailyBossChallenge.refresh(false, false)
	local targetName = target:getName()
	local tier = DailyBossChallenge.activeBossMap[targetName:lower()]
	if not tier then
		return true
	end

	local today = DailyBossChallenge.currentDay
	local awarded = {}
	local function addCandidate(p)
		if not p or not p:isPlayer() then
			return
		end
		local pid = p:getId()
		if awarded[pid] then
			return
		end
		awarded[pid] = true
		awardTierForPlayer(p, targetName, tier, today)
	end

	-- Killer
	addCandidate(player)

	-- Entire party (leader + members)
	local party = player:getParty()
	if party then
		local leader = party:getLeader()
		if leader then
			addCandidate(leader)
		end
		for _, member in ipairs(party:getMembers()) do
			addCandidate(member)
		end
	end

	-- Everyone in the boss's damage map
	local dmgMap = target:getDamageMap()
	if dmgMap then
		for cid, _ in pairs(dmgMap) do
			local attacker = Creature(cid)
			if attacker and attacker:isPlayer() then
				addCandidate(attacker)
			end
		end
	end

	return true
end

dailyBossKill:register()

-- =============================================================================
-- 3. LOGIN EVENT: REGISTER KILL HOOK & SHOW TODAY'S DAILY BOSSES
-- =============================================================================
local dailyBossLogin = CreatureEvent("DailyBossChallengeLogin")
dailyBossLogin:type("login")

function dailyBossLogin.onLogin(player)
	player:registerEvent("DailyBossChallengeKill")
	DailyBossChallenge.refresh(false, false)

	local today = DailyBossChallenge.currentDay
	local summary = {}
	for _, tier in ipairs(DailyBossChallenge.Tiers) do
		local bossName = DailyBossChallenge.activeByKey[tier.key] or "-"
		local tag = (player:getStorageValue(tier.storage) == today) and "[DONE]" or ""
		table.insert(summary, string.format("%s %s%s", bossName, tag, ""))
	end

	player:sendTextMessage(
		MESSAGE_LOOK,
		string.format("[Daily Boss Challenge] Today: %s | %s | %s. Use !dailyboss for details.",
			DailyBossChallenge.activeByKey.easy or "-",
			DailyBossChallenge.activeByKey.hard or "-",
			DailyBossChallenge.activeByKey.endgame or "-"
		)
	)
	return true
end

dailyBossLogin:register()

if Game and Game.getPlayers then
	for _, onlinePlayer in ipairs(Game.getPlayers()) do
		onlinePlayer:registerEvent("DailyBossChallengeKill")
	end
end

-- =============================================================================
-- 4. PLAYER COMMAND: !dailyboss / /dailyboss
-- =============================================================================
local dailyBossTalk = TalkAction("!dailyboss", "/dailyboss")

function dailyBossTalk.onSay(player, words, param)
	if TacoHub and TacoHub.isOtcPlayer and TacoHub.isOtcPlayer(player) then
		TacoHub.sendTab(player, "dailyboss", true)
		return true
	end
	DailyBossChallenge.refresh(false, false)
	local today = DailyBossChallenge.currentDay

	local lines = {
		"=== DAILY BOSS CHALLENGE ===",
		"Defeat today's featured bosses once per day for bonus rewards!",
		"",
	}

	local doneCount = 0
	for _, tier in ipairs(DailyBossChallenge.Tiers) do
		local bossName = DailyBossChallenge.activeByKey[tier.key] or "-"
		local isDone = (player:getStorageValue(tier.storage) == today)
		if isDone then doneCount = doneCount + 1 end
		local status = isDone and "[COMPLETED]" or "[PENDING]"

		local itemParts = {}
		for _, reward in ipairs(tier.items or {}) do
			table.insert(itemParts, string.format("%dx %s", reward.count, reward.name))
		end

		table.insert(lines, string.format("[%s] %s - %s", tier.label, bossName, status))
		table.insert(lines, string.format("  Reward: +%d HTP, +%d Dusts, %s", tier.htp, tier.dusts, table.concat(itemParts, ", ")))
		table.insert(lines, "")
	end

	local fcDone = (player:getStorageValue(DailyBossChallenge.Storages.fullClear) == today)
	table.insert(lines, string.format(
		"FULL CLEAR BONUS (%d/3) %s:\n  +%d HTP + 1x Random Powerful Imbuement Scroll (Inbox)",
		doneCount,
		fcDone and "[CLAIMED]" or "[AVAILABLE]",
		DailyBossChallenge.FullClearBonus.htp
	))

	player:showTextDialog(2815, table.concat(lines, "\n"))
	return true
end

dailyBossTalk:separator(" ")
dailyBossTalk:groupType("normal")
dailyBossTalk:register()

-- =============================================================================
-- 5. GOD COMMAND: !rerolldailyboss
-- =============================================================================
local rerollTalk = TalkAction("!rerolldailyboss", "/rerolldailyboss")

function rerollTalk.onSay(player, words, param)
	DailyBossChallenge.refresh(true, true)
	return true
end

rerollTalk:separator(" ")
rerollTalk:groupType("god")
rerollTalk:register()
