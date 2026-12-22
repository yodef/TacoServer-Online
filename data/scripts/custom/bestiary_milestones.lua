-- TacoServer Bestiary Milestones (!bestiarybonus)
-- Permanent passive bonus (+1% EXP & +1% Extra Loot Roll per 10 completed Bestiaries, up to +25%)
-- plus one-time milestone rewards at 10, 25, 50, 100, 150, and 200 completed Bestiaries.

BestiaryMilestones = BestiaryMilestones or {}

BestiaryMilestones.Config = {
	bestiariesPerBonusPercent = 10,
	maxBonusPercent = 25,
}

BestiaryMilestones.Milestones = {
	{
		count = 10,
		storage = 65630,
		htp = 500,
		label = "+500 HTP",
	},
	{
		count = 25,
		storage = 65631,
		htp = 1000,
		itemId = 23488,
		itemName = "surprise cube",
		label = "+1,000 HTP + 1x Surprise Cube",
	},
	{
		count = 50,
		storage = 65632,
		htp = 2000,
		randomImbuementScroll = true,
		label = "+2,000 HTP + 1x Random Powerful Imbuement Scroll",
	},
	{
		count = 100,
		storage = 65633,
		htp = 5000,
		itemId = 43948,
		itemName = "revised promotion scroll (+9 Wheel pts)",
		label = "+5,000 HTP + 1x Revised Promotion Scroll (+9 Wheel pts)",
	},
	{
		count = 150,
		storage = 65634,
		htp = 10000,
		itemId = 43949,
		itemName = "extended promotion scroll (+13 Wheel pts)",
		label = "+10,000 HTP + 1x Extended Promotion Scroll (+13 Wheel pts)",
	},
	{
		count = 200,
		storage = 65635,
		htp = 15000,
		itemId = 43950,
		itemName = "advanced promotion scroll (+20 Wheel pts)",
		label = "+15,000 HTP + 1x Advanced Promotion Scroll (+20 Wheel pts)",
	},
}

BestiaryMilestones.cache = BestiaryMilestones.cache or {}
BestiaryMilestones.allRaceIds = BestiaryMilestones.allRaceIds or nil

local function getAllRaceIds()
	if not BestiaryMilestones.allRaceIds or #BestiaryMilestones.allRaceIds == 0 then
		local list = Game.getBestiaryList and Game.getBestiaryList() or {}
		BestiaryMilestones.allRaceIds = list
	end
	return BestiaryMilestones.allRaceIds
end

local function computeBonusPct(completedCount)
	local cfg = BestiaryMilestones.Config
	return math.min(cfg.maxBonusPercent, math.floor(completedCount / cfg.bestiariesPerBonusPercent))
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

local function addItemToInbox(player, itemId)
	local inbox = player:getInbox()
	if not inbox then
		return false
	end
	return inbox:addItem(itemId, 1, INDEX_WHEREEVER, FLAG_NOLIMIT) ~= nil
end

function BestiaryMilestones.checkAndGrantMilestones(player, completedCount)
	local grantedAny = false
	for _, m in ipairs(BestiaryMilestones.Milestones) do
		if completedCount >= m.count and player:getStorageValue(m.storage) < 1 then
			player:setStorageValue(m.storage, 1)
			grantedAny = true

			if m.htp and m.htp > 0 then
				player:addTaskHuntingPoints(m.htp)
			end

			local rewardText = string.format("+%d HTP", m.htp or 0)
			if m.randomImbuementScroll then
				local scrollId = math.random(51444, 51467)
				addItemToInbox(player, scrollId)
				local it = ItemType(scrollId)
				rewardText = rewardText .. " + 1x " .. (it and it:getName() or "powerful imbuement scroll") .. " (Inbox)"
			elseif m.itemId then
				addItemToInbox(player, m.itemId)
				rewardText = rewardText .. " + 1x " .. (m.itemName or "reward") .. " (Inbox)"
			end

			local pos = player:getPosition()
			pos:sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
			pos:sendMagicEffect(CONST_ME_SPARKLING)
			player:sendTextMessage(
				MESSAGE_EVENT_ADVANCE,
				string.format("[Bestiary Milestone: %d Completed!] Reward: %s!", m.count, rewardText)
			)
		end
	end

	if grantedAny then
		syncTaskBoardBalances(player)
	end
	return grantedAny
end

function BestiaryMilestones.refreshPlayer(player, checkRewards)
	if not player then
		return nil
	end
	local guid = player:getGuid()
	local unlockedSet = {}
	local count = 0

	for _, raceId in ipairs(getAllRaceIds()) do
		if raceId and raceId > 0 and player:isMonsterBestiaryUnlocked(raceId) then
			unlockedSet[raceId] = true
			count = count + 1
		end
	end

	local bonusPct = computeBonusPct(count)
	local entry = {
		count = count,
		bonusPct = bonusPct,
		unlockedSet = unlockedSet,
	}
	BestiaryMilestones.cache[guid] = entry

	if checkRewards then
		BestiaryMilestones.checkAndGrantMilestones(player, count)
	end
	return entry
end

function BestiaryMilestones.getBonusPercent(player)
	if not player then
		return 0
	end
	local entry = BestiaryMilestones.cache[player:getGuid()]
	if not entry then
		entry = BestiaryMilestones.refreshPlayer(player, false)
	end
	return entry and entry.bonusPct or 0
end

-- =============================================================================
-- 1. LOGIN & LOGOUT: CACHE BESTIARY PROGRESS
-- =============================================================================
local bmLogin = CreatureEvent("BestiaryMilestonesLogin")
bmLogin:type("login")

function bmLogin.onLogin(player)
	player:registerEvent("BestiaryMilestonesKill")
	local entry = BestiaryMilestones.refreshPlayer(player, true)
	if entry and entry.bonusPct > 0 then
		player:sendTextMessage(
			MESSAGE_LOOK,
			string.format("[Bestiary Bonus] %d Bestiaries completed -> +%d%% EXP & +%d%% Extra Loot active! Type !bestiarybonus for details.", entry.count, entry.bonusPct, entry.bonusPct)
		)
	end
	return true
end

bmLogin:register()

local bmLogout = CreatureEvent("BestiaryMilestonesLogout")
bmLogout:type("logout")

function bmLogout.onLogout(player)
	if player then
		BestiaryMilestones.cache[player:getGuid()] = nil
	end
	return true
end

bmLogout:register()

-- =============================================================================
-- 2. KILL EVENT: O(1) DETECTION WHEN A NEW BESTIARY ENTRY COMPLETES
-- =============================================================================
local bmKill = CreatureEvent("BestiaryMilestonesKill")
bmKill:type("kill")

function bmKill.onKill(player, target, lastHit)
	if not player or not target or not target:isMonster() then
		return true
	end
	if target:getMaster() ~= nil then
		return true
	end

	local mType = target:getType()
	if not mType then
		return true
	end
	local raceId = mType:raceId()
	if not raceId or raceId <= 0 then
		return true
	end

	local guid = player:getGuid()
	local entry = BestiaryMilestones.cache[guid]
	if not entry then
		entry = BestiaryMilestones.refreshPlayer(player, false)
		if not entry then
			return true
		end
	end

	if entry.unlockedSet[raceId] then
		return true
	end

	-- Check after kill completes (Bestiary kill counter updates right around death)
	addEvent(function(pid, rId)
		local p = Player(pid)
		if not p then
			return
		end
		local st = BestiaryMilestones.cache[p:getGuid()]
		if not st or st.unlockedSet[rId] then
			return
		end
		if p:isMonsterBestiaryUnlocked(rId) then
			st.unlockedSet[rId] = true
			st.count = st.count + 1
			local oldPct = st.bonusPct
			st.bonusPct = computeBonusPct(st.count)
			if st.bonusPct > oldPct then
				p:sendTextMessage(
					MESSAGE_EVENT_ADVANCE,
					string.format("[Bestiary Bonus] %d Bestiaries completed! Your permanent bonus is now +%d%% EXP & +%d%% Extra Loot!", st.count, st.bonusPct, st.bonusPct)
				)
				p:getPosition():sendMagicEffect(CONST_ME_HOLYAREA)
			end
			BestiaryMilestones.checkAndGrantMilestones(p, st.count)
		end
	end, 150, player:getId(), raceId)

	return true
end

bmKill:register()

if Game and Game.getPlayers then
	for _, onlinePlayer in ipairs(Game.getPlayers()) do
		onlinePlayer:registerEvent("BestiaryMilestonesKill")
	end
end

-- =============================================================================
-- 3. EXTRA LOOT ROLL CALLBACK (+1% PER 10 COMPLETED BESTIARIES, MAX +25%)
-- =============================================================================
local bmLoot = EventCallback("MonsterOnDropLootBestiaryMilestone")

function bmLoot.monsterOnDropLoot(monster, corpse)
	if not monster or not corpse then
		return
	end

	local player = Player(corpse:getCorpseOwner())
	if not player or not player:canReceiveLoot() then
		return
	end

	local bonusPct = BestiaryMilestones.getBonusPercent(player)
	if bonusPct <= 0 or math.random(100) > bonusPct then
		return
	end

	local mType = monster:getType()
	if not mType then
		return
	end

	local lootTable = mType:generateLootRoll({ factor = 1.0, gut = false }, {}, player)
	if lootTable and next(lootTable) then
		corpse:addLoot(lootTable)
		local existingSuffix = corpse:getAttribute(ITEM_ATTRIBUTE_LOOTMESSAGE_SUFFIX) or ""
		local msgSuffix = (string.len(existingSuffix) > 0 and ", " or "") .. "bestiary bonus loot"
		corpse:setAttribute(ITEM_ATTRIBUTE_LOOTMESSAGE_SUFFIX, existingSuffix .. msgSuffix)
	end
end

bmLoot:register()

-- =============================================================================
-- 4. PLAYER COMMAND: !bestiarybonus / !milestones
-- =============================================================================
local bmTalk = TalkAction("!bestiarybonus", "/bestiarybonus", "!milestones")

function bmTalk.onSay(player, words, param)
	if TacoHub and TacoHub.isOtcPlayer and TacoHub.isOtcPlayer(player) then
		TacoHub.sendTab(player, "bestiary", true)
		return true
	end
	local entry = BestiaryMilestones.refreshPlayer(player, true)
	local count = entry and entry.count or 0
	local pct = entry and entry.bonusPct or 0
	local cfg = BestiaryMilestones.Config
	local nextStep = (pct < cfg.maxBonusPercent) and ((pct + 1) * cfg.bestiariesPerBonusPercent) or nil

	local lines = {
		"=== BESTIARY MILESTONES & PASSIVE BONUSES ===",
		"",
		string.format("Completed Bestiaries: %d", count),
		string.format("Active Passive Bonus: +%d%% EXP & +%d%% Extra Loot Roll (Max +%d%%)", pct, pct, cfg.maxBonusPercent),
		nextStep and string.format("Next Passive Tier (+%d%%): %d / %d Bestiaries", pct + 1, count, nextStep) or "Passive Bonus: MAXED!",
		"",
		"--- ONE-TIME MILESTONE REWARDS (Auto-claimed to Inbox) ---",
	}

	for _, m in ipairs(BestiaryMilestones.Milestones) do
		local claimed = player:getStorageValue(m.storage) >= 1
		local tag = claimed and "[CLAIMED]" or string.format("[%d/%d]", math.min(count, m.count), m.count)
		table.insert(lines, string.format("- %d Bestiaries %s: %s", m.count, tag, m.label))
	end

	player:showTextDialog(2815, table.concat(lines, "\n"))
	return true
end

bmTalk:separator(" ")
bmTalk:groupType("normal")
bmTalk:register()
