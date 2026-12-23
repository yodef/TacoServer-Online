-- TacoServer Unified OTClient Redemption Hub Backend (ExtendedOpcode 211)
-- Supports: !supplies, !rebirth, !toprebirth, !dailyboss, !bestiarybonus, !zone
-- 100% hybrid: official Tibia 15.25 clients continue using their ModalWindow / TextDialog.

TacoHub = TacoHub or {}
TacoHub.OPCODE = 211
TacoHub.otcPlayers = TacoHub.otcPlayers or {}

local function jsonEscape(str)
	str = tostring(str or "")
	str = str:gsub("\\", "\\\\")
	str = str:gsub('"', '\\"')
	str = str:gsub("\n", "\\n")
	str = str:gsub("\r", "\\r")
	str = str:gsub("\t", "\\t")
	return '"' .. str .. '"'
end

local function jsonEncode(val)
	local t = type(val)
	if t == "nil" then
		return "null"
	elseif t == "boolean" then
		return val and "true" or "false"
	elseif t == "number" then
		if val ~= val or val == math.huge or val == -math.huge then
			return "0"
		end
		return tostring(val)
	elseif t == "string" then
		return jsonEscape(val)
	elseif t == "table" then
		local isArray = true
		local maxIdx = 0
		for k, _ in pairs(val) do
			if type(k) ~= "number" or k <= 0 or math.floor(k) ~= k then
				isArray = false
				break
			end
			if k > maxIdx then
				maxIdx = k
			end
		end
		if isArray and maxIdx > 0 then
			local parts = {}
			for i = 1, maxIdx do
				parts[i] = jsonEncode(val[i])
			end
			return "[" .. table.concat(parts, ",") .. "]"
		elseif isArray and next(val) == nil then
			return "[]"
		else
			local parts = {}
			for k, v in pairs(val) do
				table.insert(parts, jsonEscape(tostring(k)) .. ":" .. jsonEncode(v))
			end
			return "{" .. table.concat(parts, ",") .. "}"
		end
	end
	return "null"
end

local function isActualOtClient(player)
	if not player or not player:isPlayer() then
		return false
	end
	local client = player:getClient()
	local osId = client and tonumber(client.os) or 0
	return osId >= (CLIENTOS_OTCLIENT_LINUX or 10)
end

local function sendExtendedOpcode(player, opcode, payload)
	if not isActualOtClient(player) then
		return
	end
	local msg = NetworkMessage()
	msg:addByte(0x32)
	msg:addByte(opcode)
	msg:addString(payload)
	msg:sendToPlayer(player)
end

local function isInPz(player)
	local tile = player:getTile()
	return tile ~= nil and tile:hasFlag(TILESTATE_PROTECTIONZONE)
end

local function titleCaseList(list)
	local out = {}
	for _, m in ipairs(list or {}) do
		table.insert(out, (m:gsub("(%a)([%w_']*)", function(a, b) return a:upper() .. b:lower() end)))
	end
	return table.concat(out, ", ")
end

function TacoHub.isOtcPlayer(player)
	if not isActualOtClient(player) then
		return false
	end
	local guid = player:getGuid()
	if TacoHub.otcPlayers[guid] then
		return true
	end
	if TaskSystem and TaskSystem.otcPlayers and TaskSystem.otcPlayers[guid] then
		return true
	end
	return false
end

local function buildSuppliesData(player)
	local categories = {}
	local estCost = 0
	local estWeight = 0
	local presetCount = 0

	if QuickRefill and QuickRefill.Categories then
		for _, cat in ipairs(QuickRefill.Categories) do
			local itemsOut = {}
			for _, it in ipairs(cat.items) do
				local target = QuickRefill.getPresetAmount and QuickRefill.getPresetAmount(player, it.id) or 0
				local current = player:getItemCount(it.id)
				local missing = math.max(0, target - current)
				local iType = ItemType(it.id)
				local clientId = (iType and iType.getClientId and iType:getClientId() > 0) and iType:getClientId() or it.id
				local unitWeight = iType and iType:getWeight(1) or 0
				if target > 0 then
					presetCount = presetCount + 1
					estCost = estCost + (missing * it.price)
					estWeight = estWeight + (missing * unitWeight)
				end
				table.insert(itemsOut, {
					id = it.id,
					clientId = clientId,
					name = it.name,
					price = it.price,
					current = current,
					target = target,
					missing = missing,
				})
			end
			table.insert(categories, {
				key = cat.key,
				name = cat.name,
				items = itemsOut,
			})
		end
	end

	return {
		goldTotal = player:getMoney() + player:getBankBalance(),
		bankBalance = player:getBankBalance(),
		freeCap = math.floor(player:getFreeCapacity() / 100),
		estCost = estCost,
		estWeight = math.floor(estWeight / 100),
		presetCount = presetCount,
		amounts = (QuickRefill and QuickRefill.Amounts) or { 0, 50, 100, 200, 300, 500, 800, 1000, 1500, 2000 },
		categories = categories,
	}
end

local function buildRebirthData(player)
	local cfg = (RebirthSystem and RebirthSystem.Config) or { requiredLevel = 1000, resetLevel = 8 }
	local rb = player.getRebirths and player:getRebirths() or 0
	local nextRb = rb + 1
	local lvl = player:getLevel()
	local currentSummary = (rb > 0 and RebirthSystem and RebirthSystem.getBonusSummary) and RebirthSystem.getBonusSummary(rb) or "None yet. Reach Level " .. tostring(cfg.requiredLevel) .. " to unlock your first Rebirth!"
	local nextSummary = (RebirthSystem and RebirthSystem.getBonusSummary) and RebirthSystem.getBonusSummary(nextRb) or ""

	local leaderboard = {}
	local resultId = db.storeQuery(
		"SELECT `name`, `rebirths`, `level` FROM `players` WHERE `group_id` < 4 AND `account_id` != 1 AND `deletion` = 0 ORDER BY `rebirths` DESC, `level` DESC, `experience` DESC LIMIT 10;"
	)
	local rank = 0
	if resultId then
		repeat
			rank = rank + 1
			table.insert(leaderboard, {
				rank = rank,
				name = Result.getString(resultId, "name"),
				rebirths = Result.getNumber(resultId, "rebirths"),
				level = Result.getNumber(resultId, "level"),
			})
		until not Result.next(resultId)
		Result.free(resultId)
	end

	return {
		rebirths = rb,
		nextRebirth = nextRb,
		level = lvl,
		requiredLevel = cfg.requiredLevel or 1000,
		resetLevel = cfg.resetLevel or 8,
		canRebirth = lvl >= (cfg.requiredLevel or 1000),
		currentBonuses = currentSummary,
		nextBonuses = nextSummary,
		leaderboard = leaderboard,
	}
end

local function buildDailyBossData(player)
	if DailyBossChallenge and DailyBossChallenge.refresh then
		DailyBossChallenge.refresh(false, false)
	end
	local today = (DailyBossChallenge and DailyBossChallenge.currentDay) or 0
	local tiersOut = {}
	local doneCount = 0

	if DailyBossChallenge and DailyBossChallenge.Tiers then
		for _, tier in ipairs(DailyBossChallenge.Tiers) do
			local bossName = DailyBossChallenge.activeByKey[tier.key] or "-"
			local done = (player:getStorageValue(tier.storage) == today)
			if done then
				doneCount = doneCount + 1
			end
			local itemParts = {}
			for _, reward in ipairs(tier.items or {}) do
				table.insert(itemParts, string.format("%dx %s", reward.count, reward.name))
			end
			table.insert(tiersOut, {
				key = tier.key,
				label = tier.label,
				bossName = bossName,
				done = done,
				htp = tier.htp or 0,
				dusts = tier.dusts or 0,
				items = table.concat(itemParts, ", "),
			})
		end
	end

	local fcDone = DailyBossChallenge and DailyBossChallenge.Storages and (player:getStorageValue(DailyBossChallenge.Storages.fullClear) == today) or false
	local fcHtp = (DailyBossChallenge and DailyBossChallenge.FullClearBonus and DailyBossChallenge.FullClearBonus.htp) or 500

	-- Seconds until midnight server time
	local now = os.date("*t")
	local secLeft = (23 - now.hour) * 3600 + (59 - now.min) * 60 + (60 - now.sec)
	local resetText = string.format("%dh %dm", math.floor(secLeft / 3600), math.floor((secLeft % 3600) / 60))

	return {
		doneCount = doneCount,
		totalTiers = #tiersOut,
		fullClearDone = fcDone,
		fullClearHtp = fcHtp,
		fullClearReward = string.format("+%d HTP + 1x Random Powerful Imbuement Scroll (Inbox)", fcHtp),
		resetIn = resetText,
		tiers = tiersOut,
	}
end

local function buildBestiaryData(player)
	local entry = (BestiaryMilestones and BestiaryMilestones.refreshPlayer) and BestiaryMilestones.refreshPlayer(player, true) or { count = 0, bonusPct = 0 }
	local cfg = (BestiaryMilestones and BestiaryMilestones.Config) or { bestiariesPerBonusPercent = 10, maxBonusPercent = 25 }
	local count = entry.count or 0
	local pct = entry.bonusPct or 0
	local nextStep = (pct < cfg.maxBonusPercent) and ((pct + 1) * cfg.bestiariesPerBonusPercent) or 0

	local milestones = {}
	if BestiaryMilestones and BestiaryMilestones.Milestones then
		for _, m in ipairs(BestiaryMilestones.Milestones) do
			table.insert(milestones, {
				count = m.count,
				progress = math.min(count, m.count),
				claimed = player:getStorageValue(m.storage) >= 1,
				htp = m.htp or 0,
				label = m.label or "",
			})
		end
	end

	return {
		completed = count,
		bonusPct = pct,
		maxBonusPct = cfg.maxBonusPercent or 25,
		perPercent = cfg.bestiariesPerBonusPercent or 10,
		nextStep = nextStep,
		milestones = milestones,
	}
end

local function buildZonesData()
	if BoostedZones and (not BoostedZones.activeMid or not BoostedZones.activeHigh) then
		BoostedZones.rotate(false)
	end
	local cfg = (BoostedZones and BoostedZones.Config) or { expBonusPercent = 25, extraLootChance = 25 }
	local mid = BoostedZones and BoostedZones.activeMid
	local high = BoostedZones and BoostedZones.activeHigh

	local midPool = {}
	for _, z in ipairs((BoostedZones and BoostedZones.MidZones) or {}) do
		table.insert(midPool, z.name)
	end
	local highPool = {}
	for _, z in ipairs((BoostedZones and BoostedZones.HighZones) or {}) do
		table.insert(highPool, z.name)
	end

	return {
		expBonus = cfg.expBonusPercent or 25,
		lootBonus = cfg.extraLootChance or 25,
		remaining = (BoostedZones and BoostedZones.getRemainingText) and BoostedZones.getRemainingText() or "-",
		midZone = {
			name = mid and mid.name or "-",
			monsters = mid and titleCaseList(mid.monsters) or "-",
		},
		highZone = {
			name = high and high.name or "-",
			monsters = high and titleCaseList(high.monsters) or "-",
		},
		midPool = midPool,
		highPool = highPool,
	}
end

function TacoHub.sendTab(player, tabName, openWindow, statusMessage, statusType)
	if not player then
		return
	end
	tabName = (tabName or "supplies"):lower()
	local data = nil
	if tabName == "supplies" then
		data = buildSuppliesData(player)
	elseif tabName == "rebirth" then
		data = buildRebirthData(player)
	elseif tabName == "dailyboss" then
		data = buildDailyBossData(player)
	elseif tabName == "bestiary" then
		data = buildBestiaryData(player)
	elseif tabName == "zones" then
		data = buildZonesData()
	else
		tabName = "supplies"
		data = buildSuppliesData(player)
	end

	local payload = {
		action = "tabData",
		tab = tabName,
		openWindow = openWindow == true,
		inPz = isInPz(player),
		htp = player:getTaskHuntingPoints(),
		level = player:getLevel(),
		rebirths = player.getRebirths and player:getRebirths() or 0,
		message = statusMessage or "",
		messageType = statusType or "info",
		data = data,
	}

	sendExtendedOpcode(player, TacoHub.OPCODE, jsonEncode(payload))
end

-- =============================================================================
-- EXTENDED OPCODE HANDLER (OPCODE 211)
-- =============================================================================
local hubOpcode = CreatureEvent("TacoHubExtendedOpcode")
hubOpcode:type("extendedopcode")

function hubOpcode.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= TacoHub.OPCODE then
		return true
	end

	buffer = tostring(buffer or "")
	local parts = {}
	for part in buffer:gmatch("[^|]+") do
		table.insert(parts, part)
	end
	local cmd = (parts[1] or ""):lower()
	local arg1 = parts[2]
	local arg2 = parts[3]

	TacoHub.otcPlayers[player:getGuid()] = true
	if TaskSystem and TaskSystem.otcPlayers then
		TaskSystem.otcPlayers[player:getGuid()] = true
	end

	if cmd == "hello" then
		TacoHub.sendTab(player, "zones", false, "", "info")
	elseif cmd == "open" then
		TacoHub.sendTab(player, arg1 or "supplies", true, "", "info")
	elseif cmd == "refresh" or cmd == "tab" then
		TacoHub.sendTab(player, arg1 or "supplies", false, "", "info")
	elseif cmd == "supplies_set" then
		local itemId = tonumber(arg1)
		local amount = tonumber(arg2)
		if itemId and amount and QuickRefill and QuickRefill.ItemById and QuickRefill.ItemById[itemId] then
			amount = math.max(0, math.min(5000, math.floor(amount)))
			QuickRefill.setPresetAmount(player, itemId, amount)
			local it = QuickRefill.ItemById[itemId]
			local msg = (amount == 0)
				and string.format("Removed %s from your preset.", it.name)
				or string.format("Set %s target to %d.", it.name, amount)
			TacoHub.sendTab(player, "supplies", false, msg, "info")
		else
			TacoHub.sendTab(player, "supplies", false, "Invalid item or amount.", "error")
		end
	elseif cmd == "supplies_refill" then
		if QuickRefill and QuickRefill.executeRefill then
			local ok, summary = QuickRefill.executeRefill(player)
			TacoHub.sendTab(player, "supplies", false, summary or "", ok and "success" or "error")
		end
	elseif cmd == "supplies_clear" then
		if QuickRefill and QuickRefill.clearPreset then
			QuickRefill.clearPreset(player)
			player:sendTextMessage(MESSAGE_LOOK, "[Quick Supplies] Your supply preset has been cleared.")
			TacoHub.sendTab(player, "supplies", false, "Supply preset cleared.", "info")
		end
	elseif cmd == "rebirth_perform" then
		if not player.performRebirth then
			TacoHub.sendTab(player, "rebirth", false, "Rebirth system unavailable.", "error")
			return true
		end
		local ok, err = player:performRebirth()
		if not ok then
			local msg = tostring(err or "Cannot perform Rebirth right now.")
			player:sendTextMessage(MESSAGE_STATUS, msg)
			player:getPosition():sendMagicEffect(CONST_ME_POFF)
			TacoHub.sendTab(player, "rebirth", false, msg, "error")
		end
	end

	return true
end

hubOpcode:register()

local hubLogin = CreatureEvent("TacoHubOtcLogin")
hubLogin:type("login")

function hubLogin.onLogin(player)
	TacoHub.otcPlayers[player:getGuid()] = nil
	if isActualOtClient(player) then
		player:registerEvent("TacoHubExtendedOpcode")
	end
	return true
end

hubLogin:register()

local hubLogout = CreatureEvent("TacoHubOtcLogout")
hubLogout:type("logout")

function hubLogout.onLogout(player)
	if player then
		TacoHub.otcPlayers[player:getGuid()] = nil
	end
	return true
end

hubLogout:register()
