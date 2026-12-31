-- TacoServer Zone Boosts System (Extended Opcode 222)
-- Pooled GP donations per hunting region:
--   Lvl 1:  3M gp -> +50% respawn
--   Lvl 2:  5M gp -> +50% respawn, +20% EXP, +30% loot
--   Lvl 3: 10M gp -> +100% respawn, +40% EXP, +30% loot
--   Lvl 4: 15M gp -> +100% respawn, +70% EXP, +70% loot
--   Lvl 5: 20M gp -> +150% respawn, +100% EXP, +100% loot
--   Renew (at Lvl 5): 10M gp -> tops timer up to 24 hours (repeatable)

local OPCODE_ZONES = 222
local DURATION_SECONDS = 48 * 3600 -- 2 days on level upgrade
local RENEW_DURATION_SECONDS = 24 * 3600 -- up to 24 hours on Level 5 renew
local RENEW_COST = 10000000

local LEVELS = {
	[0] = { cost = 0,        respawn = 0,   exp = 0,   loot = 0 },
	[1] = { cost = 3000000,  respawn = 50,  exp = 0,   loot = 0 },
	[2] = { cost = 5000000,  respawn = 50,  exp = 20,  loot = 30 },
	[3] = { cost = 10000000, respawn = 100, exp = 40,  loot = 30 },
	[4] = { cost = 15000000, respawn = 100, exp = 70,  loot = 70 },
	[5] = { cost = 20000000, respawn = 150, exp = 100, loot = 100 },
}
local MAX_LEVEL = 5

-- Each zone has one or more bounding boxes { x1, y1, z1, x2, y2, z2 }
local ZONES = {
	{ id = "edron",          name = "Edron & Hero Cave",     tier = "Low/Mid",  boxes = { { 33080, 31580, 0, 33380, 31940, 15 } } },
	{ id = "liberty_bay",    name = "Liberty Bay & Goroma",  tier = "Low/Mid",  boxes = { { 31950, 32500, 0, 32460, 32940, 15 } } },
	{ id = "tiquanda",       name = "Tiquanda / Port Hope",  tier = "Low/Mid",  boxes = { { 32450, 32520, 0, 32980, 32980, 15 } } },
	{ id = "darama",         name = "Darama / Ankrahmun",    tier = "Low/Mid",  boxes = { { 32980, 32280, 0, 33400, 32950, 15 } } },
	{ id = "yalahar",        name = "Yalahar Quarters",      tier = "Mid",      boxes = { { 32600, 31020, 0, 32980, 31400, 15 } } },
	{ id = "zao",            name = "Zao & Draken Walls",    tier = "Mid",      boxes = { { 32880, 31040, 0, 33450, 31640, 15 } } },
	{ id = "asura_palace",   name = "Asura Palace & Mirror", tier = "High",     boxes = { { 32780, 32640, 0, 32990, 32860, 15 } } },
	{ id = "oskayaat",       name = "Oskayaat",              tier = "High",     boxes = { { 33000, 32840, 0, 33180, 33050, 15 } } },
	{ id = "roshamuul",      name = "Roshamuul & Prison",    tier = "High",     boxes = { { 33440, 32260, 0, 33840, 32700, 15 } } },
	{ id = "oramond",        name = "Oramond / Catacombs",   tier = "High",     boxes = { { 33380, 31720, 0, 33820, 32140, 15 } } },
	{ id = "feyrist",        name = "Feyrist & Krailos",     tier = "Mid/High", boxes = { { 33410, 32100, 0, 33780, 32420, 15 } } },
	{ id = "issavi",         name = "Issavi / Kilmaresh",    tier = "High",     boxes = { { 33720, 31380, 0, 34120, 31820, 15 } } },
	{ id = "secret_library", name = "Secret Library",        tier = "End-Game", boxes = { { 32400, 32540, 8, 32800, 32840, 15 } } },
	{ id = "ferumbras_asc",  name = "Ferumbras' Ascendant",  tier = "End-Game", boxes = { { 33220, 31350, 10, 33660, 31650, 15 } } },
	{ id = "cobra_bastion",  name = "Cobra Bastion",         tier = "High",     boxes = { { 33340, 32600, 0, 33480, 32760, 15 } } },
	{ id = "falcon_bastion", name = "Falcon Bastion",        tier = "High",     boxes = { { 33280, 31200, 0, 33420, 31400, 15 } } },
	{ id = "lion_bastion",   name = "Lion Bastion",          tier = "High",     boxes = { { 33050, 32220, 0, 33200, 32380, 15 } } },
	{ id = "marapur",        name = "Marapur / Nagas",       tier = "High",     boxes = { { 33700, 32580, 0, 33980, 32940, 15 } } },
	{ id = "soul_war",       name = "Soul War",              tier = "End-Game", boxes = { { 33600, 31500, 8, 34020, 31900, 15 } } },
	{ id = "rotten_blood",   name = "Rotten Blood / Gnomprona", tier = "End-Game", boxes = { { 33480, 32780, 8, 34050, 33150, 15 } } },
}

local ZONE_BY_ID = {}
for _, z in ipairs(ZONES) do
	ZONE_BY_ID[z.id] = z
end

local zoneState = {}

local function ensureTable()
	db.query([[
		CREATE TABLE IF NOT EXISTS `map_zone_boosts` (
			`zone_id` VARCHAR(48) NOT NULL,
			`level` TINYINT UNSIGNED NOT NULL DEFAULT 0,
			`donated` BIGINT UNSIGNED NOT NULL DEFAULT 0,
			`expires_at` BIGINT UNSIGNED NOT NULL DEFAULT 0,
			`total_donated` BIGINT UNSIGNED NOT NULL DEFAULT 0,
			PRIMARY KEY (`zone_id`)
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
	]])
end

local function loadStates()
	ensureTable()
	local now = os.time()
	for _, z in ipairs(ZONES) do
		zoneState[z.id] = { level = 0, donated = 0, expiresAt = 0, totalDonated = 0 }
	end
	local res = db.storeQuery("SELECT `zone_id`, `level`, `donated`, `expires_at`, `total_donated` FROM `map_zone_boosts`")
	if res then
		repeat
			local zid = result.getString(res, "zone_id")
			local lvl = math.min(MAX_LEVEL, result.getNumber(res, "level") or 0)
			local don = result.getNumber(res, "donated") or 0
			local exp = result.getNumber(res, "expires_at") or 0
			local tot = result.getNumber(res, "total_donated") or 0
			if ZONE_BY_ID[zid] then
				if lvl > 0 and exp > 0 and now >= exp then
					lvl = 0
					don = 0
					exp = 0
				end
				zoneState[zid] = { level = lvl, donated = don, expiresAt = exp, totalDonated = tot }
			end
		until not result.next(res)
		result.free(res)
	end
end

local function saveState(zoneId)
	local s = zoneState[zoneId]
	if not s then return end
	db.query(string.format(
		"INSERT INTO `map_zone_boosts` (`zone_id`, `level`, `donated`, `expires_at`, `total_donated`) " ..
		"VALUES (%s, %d, %d, %d, %d) " ..
		"ON DUPLICATE KEY UPDATE `level` = %d, `donated` = %d, `expires_at` = %d, `total_donated` = %d",
		db.escapeString(zoneId), s.level, s.donated, s.expiresAt, s.totalDonated,
		s.level, s.donated, s.expiresAt, s.totalDonated
	))
end

local function syncRespawnToCpp(zoneId)
	-- Safe hook when C++ binding exists (Fase 2)
	if Game.setZoneRespawnBoost then
		local z = ZONE_BY_ID[zoneId]
		local s = zoneState[zoneId]
		if not z or not s then return end
		local now = os.time()
		local active = (s.level > 0 and (s.expiresAt == 0 or now < s.expiresAt))
		local pct = active and LEVELS[s.level].respawn or 0
		for i, b in ipairs(z.boxes) do
			Game.setZoneRespawnBoost(zoneId .. "_" .. i, b[1], b[2], b[3], b[4], b[5], b[6], pct)
		end
	end
end

local function syncAllRespawns()
	for _, z in ipairs(ZONES) do
		syncRespawnToCpp(z.id)
	end
end

local function checkExpiry(zoneId)
	local s = zoneState[zoneId]
	if not s then return end
	if s.level > 0 and s.expiresAt > 0 and os.time() >= s.expiresAt then
		s.level = 0
		s.donated = 0
		s.expiresAt = 0
		saveState(zoneId)
		syncRespawnToCpp(zoneId)
	end
end

local function getZoneAt(pos)
	if not pos then return nil end
	for _, z in ipairs(ZONES) do
		for _, b in ipairs(z.boxes) do
			if pos.x >= b[1] and pos.x <= b[4] and pos.y >= b[2] and pos.y <= b[5] and pos.z >= b[3] and pos.z <= b[6] then
				return z
			end
		end
	end
	return nil
end

local function getBonusesAt(pos)
	local z = getZoneAt(pos)
	if not z then return nil end
	checkExpiry(z.id)
	local s = zoneState[z.id]
	if not s or s.level <= 0 then return nil end
	local lv = LEVELS[s.level]
	return {
		zoneId = z.id,
		zoneName = z.name,
		level = s.level,
		respawnPct = lv.respawn,
		expPct = lv.exp,
		lootPct = lv.loot,
	}
end

_G.TacoZoneBoosts = {
	getZoneAt = getZoneAt,
	getBonusesAt = getBonusesAt,
}

local function jsonEscape(str)
	str = tostring(str or "")
	return str:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\r", "\\r"):gsub("\n", "\\n")
end

local function sendZonesPayload(player)
	local now = os.time()
	local curZone = getZoneAt(player:getPosition())
	local curZoneId = curZone and curZone.id or ""
	local parts = {}
	for _, z in ipairs(ZONES) do
		checkExpiry(z.id)
		local s = zoneState[z.id]
		local lv = LEVELS[s.level]
		local isMax = (s.level >= MAX_LEVEL)
		local goal = isMax and RENEW_COST or LEVELS[s.level + 1].cost
		local remaining = (s.level > 0 and s.expiresAt > now) and (s.expiresAt - now) or 0
		parts[#parts + 1] = string.format(
			'{"id":"%s","name":"%s","tier":"%s","lvl":%d,"don":%d,"goal":%d,"rem":%d,"resp":%d,"exp":%d,"loot":%d,"max":%s}',
			jsonEscape(z.id), jsonEscape(z.name), jsonEscape(z.tier),
			s.level, s.donated, goal, remaining,
			lv.respawn, lv.exp, lv.loot,
			isMax and "true" or "false"
		)
	end
	local payload = string.format(
		'{"action":"list","bank":%d,"cur":"%s","zones":[%s]}',
		player:getBankBalance(), jsonEscape(curZoneId), table.concat(parts, ",")
	)
	player:sendExtendedOpcode(OPCODE_ZONES, payload)
end

local function handleDonate(player, zoneId, amount)
	local z = ZONE_BY_ID[zoneId]
	if not z then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Zone not found.")
		return
	end
	amount = math.floor(tonumber(amount) or 0)
	if amount <= 0 then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Please enter a valid gold amount.")
		return
	end
	local bank = player:getBankBalance()
	if bank < amount then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You do not have enough gold in your bank account.")
		return
	end

	checkExpiry(zoneId)
	local s = zoneState[zoneId]
	local now = os.time()

	-- Charge bank safely
	player:setBankBalance(bank - amount)
	s.donated = s.donated + amount
	s.totalDonated = s.totalDonated + amount

	local leveledUp = false
	local renewed = false

	-- Advance through as many levels as accumulated donations allow
	while s.level < MAX_LEVEL do
		local nextCost = LEVELS[s.level + 1].cost
		if s.donated >= nextCost then
			s.donated = s.donated - nextCost
			s.level = s.level + 1
			s.expiresAt = now + DURATION_SECONDS
			leveledUp = true
		else
			break
		end
	end

	-- At MAX level, donating RENEW_COST tops the timer up to 24 hours (never shrinks longer timers)
	if not leveledUp and s.level >= MAX_LEVEL and s.donated >= RENEW_COST then
		s.donated = s.donated - RENEW_COST
		s.expiresAt = math.max(s.expiresAt, now + RENEW_DURATION_SECONDS)
		renewed = true
	end

	saveState(zoneId)
	syncRespawnToCpp(zoneId)

	local lv = LEVELS[s.level]
	if leveledUp then
		Game.broadcastMessage(string.format(
			"[Zone Boost] %s reached Level %d! (+%d%% Respawn, +%d%% EXP, +%d%% Loot for 48 hours) - thanks to %s!",
			z.name, s.level, lv.respawn, lv.exp, lv.loot, player:getName()
		), MESSAGE_EVENT_ADVANCE)
	elseif renewed then
		Game.broadcastMessage(string.format(
			"[Zone Boost] %s (Level 5 MAX) was renewed up to 24 hours! (+%d%% Respawn, +%d%% EXP, +%d%% Loot) - thanks to %s!",
			z.name, lv.respawn, lv.exp, lv.loot, player:getName()
		), MESSAGE_EVENT_ADVANCE)
	else
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format(
			"You donated %d gp to %s!", amount, z.name
		))
	end

	sendZonesPayload(player)
end

-- Extended opcode 222
local zonesOpcode = CreatureEvent("TacoZonesOpcode")
function zonesOpcode.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE_ZONES or not player or not buffer then
		return
	end
	if buffer == "open" or buffer == "refresh" then
		sendZonesPayload(player)
		return
	end
	local parts = {}
	for p in string.gmatch(buffer, "[^|]+") do
		table.insert(parts, p)
	end
	if parts[1] == "donate" then
		handleDonate(player, parts[2] or "", tonumber(parts[3]) or 0)
	end
end
zonesOpcode:type("extendedopcode")
zonesOpcode:register()

local zonesLogin = CreatureEvent("TacoZonesLogin")
function zonesLogin.onLogin(player)
	player:registerEvent("TacoZonesOpcode")
	return true
end
zonesLogin:register()

-- Startup loader
local zonesStartup = GlobalEvent("TacoZonesStartup")
function zonesStartup.onStartup()
	loadStates()
	syncAllRespawns()
	return true
end
zonesStartup:register()

-- Also load immediately in case of /reload scripts
loadStates()
syncAllRespawns()

-- Talkaction !zones / !boosts
local zonesCmd = TalkAction("!zones", "!boosts")
function zonesCmd.onSay(player, words, param)
	sendZonesPayload(player)
	return true
end
zonesCmd:groupType("normal")
zonesCmd:register()

-- EXP Boost hook (100% live in Lua)
local expCallback = EventCallback("TacoZonesExpBoost")
function expCallback.playerOnGainExperience(player, target, exp, rawExp)
	if not player or not target or not target:isMonster() or exp <= 0 then
		return exp
	end
	local b = getBonusesAt(target:getPosition())
	if b and b.expPct > 0 then
		return math.floor(exp * (100 + b.expPct) / 100)
	end
	return exp
end
expCallback:register()

-- Loot Boost hook (100% live in Lua: extra chance to duplicate non-unique dropped loot stack up to lootPct%)
local lootCallback = EventCallback("TacoZonesLootBoost")
function lootCallback.monsterOnDropLoot(monster, corpse)
	if not monster or not corpse then
		return
	end
	local b = getBonusesAt(monster:getPosition())
	if not b or b.lootPct <= 0 then
		return
	end
	local chance = b.lootPct -- 30, 70, or 100%
	if math.random(1, 100) <= chance then
		local items = corpse:getItems()
		if items and #items > 0 then
			local picked = items[math.random(1, #items)]
			if picked and not picked:isContainer() then
				local count = picked:getCount()
				local it = ItemType(picked:getId())
				if it and it:isStackable() then
					corpse:addItem(picked:getId(), math.max(1, math.floor(count * 0.5)))
				elseif picked:getId() > 100 then
					corpse:addItem(picked:getId(), 1)
				end
			end
		end
	end
end
lootCallback:register()
