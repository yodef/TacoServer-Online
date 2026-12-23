-- TacoServer Boss War Arena OTClient Redemption Backend (ExtendedOpcode 214)
-- Synchronizes difficulty selection, arena lever requirements, accumulated points,
-- and chest reward tiers with the OTCR game_taco_bosswar window.

BossWarOtc = BossWarOtc or {}
BossWarOtc.OPCODE = 214
BossWarOtc.STORAGE_POINTS = 15052
BossWarOtc.STORAGE_DIFFICULTY = 15054
BossWarOtc.MAX_REWARD_POINTS = 3000

BossWarOtc.DIFFICULTIES = {
	{
		id = 0,
		key = "easy",
		name = "EASY",
		itemId = 22723,
		itemName = "Platinum Token",
		cost = 1,
		waves = "4 Minor Bosses (1 every 2 min)",
		color = "#66dd88",
	},
	{
		id = 1,
		key = "medium",
		name = "MEDIUM",
		itemId = 20272,
		itemName = "Bronze Epic Key",
		cost = 1,
		waves = "3 Minor (every 2 min) + 1 Major (min 5)",
		color = "#88ccff",
	},
	{
		id = 2,
		key = "hard",
		name = "HARD",
		itemId = 20270,
		itemName = "Silver Epic Key",
		cost = 1,
		waves = "W1: 2 Minor | W2 (3m): 2 Minor + 1 Major",
		color = "#ffcc55",
	},
	{
		id = 3,
		key = "inferno",
		name = "INFERNO",
		itemId = 20273,
		itemName = "Golden Epic Key",
		cost = 1,
		waves = "3 Minor + 2 Major Bosses at once",
		color = "#ff8844",
	},
	{
		id = 4,
		key = "nightmare",
		name = "NIGHTMARE",
		itemId = 20271,
		itemName = "Platinum Epic Key",
		cost = 1,
		waves = "4 Minor + 3 Major Bosses at once",
		color = "#ff4466",
	},
	{
		id = 5,
		key = "deathmatch",
		name = "DEATHMATCH",
		itemId = 22723,
		itemName = "Platinum Token",
		cost = 5,
		waves = "8 Minor in waves + 1 Major (min 5)",
		color = "#dd66ff",
	},
}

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
		local parts = {}
		if isArray and maxIdx > 0 then
			for i = 1, maxIdx do
				table.insert(parts, jsonEncode(val[i]))
			end
			return "[" .. table.concat(parts, ",") .. "]"
		elseif isArray and maxIdx == 0 then
			return "[]"
		else
			for k, v in pairs(val) do
				table.insert(parts, jsonEscape(k) .. ":" .. jsonEncode(v))
			end
			return "{" .. table.concat(parts, ",") .. "}"
		end
	end
	return "null"
end

local function getChestRewards(pts)
	if pts >= 3000 then
		return 15, 30
	elseif pts >= 2700 then
		return 12, 27
	elseif pts >= 2400 then
		return 11, 23
	elseif pts >= 2100 then
		return 9, 20
	elseif pts >= 1800 then
		return 8, 18
	elseif pts >= 1500 then
		return 7, 13
	elseif pts >= 1200 then
		return 5, 11
	elseif pts >= 900 then
		return 4, 9
	elseif pts >= 600 then
		return 2, 5
	elseif pts >= 300 then
		return 1, 2
	end
	return 0, 0
end

function BossWarOtc.getDifficultyInfo(diffId)
	diffId = tonumber(diffId) or 0
	if diffId < 0 then
		diffId = 0
	elseif diffId > 5 then
		diffId = 5
	end
	for _, d in ipairs(BossWarOtc.DIFFICULTIES) do
		if d.id == diffId then
			return d
		end
	end
	return BossWarOtc.DIFFICULTIES[1]
end

function BossWarOtc.sendState(player, openWindow, statusMessage, statusType)
	if not player then
		return
	end

	local pts = player:getStorageValue(BossWarOtc.STORAGE_POINTS)
	if not pts or pts < 0 then
		pts = 0
	end

	local diff = player:getStorageValue(BossWarOtc.STORAGE_DIFFICULTY)
	if not diff or diff < 0 then
		diff = 0
	elseif diff > 5 then
		diff = 5
	end

	local cubes, boxes = getChestRewards(pts)
	local estExp = math.floor((pts * 0.7) * (player:getLevel() * 40))

	local diffsOut = {}
	for _, d in ipairs(BossWarOtc.DIFFICULTIES) do
		local hasCount = player:getItemCount(d.itemId)
		table.insert(diffsOut, {
			id = d.id,
			key = d.key,
			name = d.name,
			itemId = d.itemId,
			itemName = d.itemName,
			cost = d.cost,
			playerHas = hasCount,
			canEnter = hasCount >= d.cost,
			waves = d.waves,
			color = d.color,
		})
	end

	local payload = {
		action = "state",
		openWindow = openWindow == true,
		points = pts,
		maxPoints = BossWarOtc.MAX_REWARD_POINTS,
		canClaimMax = pts >= BossWarOtc.MAX_REWARD_POINTS,
		canClaimCubes = pts >= 300,
		cubes = cubes,
		boxes = boxes,
		estExp = estExp,
		difficulty = diff,
		difficulties = diffsOut,
		message = statusMessage or "",
		messageType = statusType or "info",
	}

	player:sendExtendedOpcode(BossWarOtc.OPCODE, jsonEncode(payload))
end

local bwOpcode = CreatureEvent("BossWarExtendedOpcode")
bwOpcode:type("extendedopcode")

function bwOpcode.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= BossWarOtc.OPCODE then
		return true
	end

	buffer = tostring(buffer or "")
	local parts = {}
	for part in buffer:gmatch("[^|]+") do
		table.insert(parts, part)
	end
	local cmd = (parts[1] or ""):lower()
	local arg1 = parts[2]

	if cmd == "open" then
		BossWarOtc.sendState(player, true, "", "info")
	elseif cmd == "refresh" then
		BossWarOtc.sendState(player, false, "", "info")
	elseif cmd == "set" then
		local diffId = tonumber(arg1)
		if diffId and diffId >= 0 and diffId <= 5 then
			diffId = math.floor(diffId)
			player:setStorageValue(BossWarOtc.STORAGE_DIFFICULTY, diffId)
			local info = BossWarOtc.getDifficultyInfo(diffId)
			if diffId == 5 then
				player:say("Boss War Arena mode set to: " .. info.name, TALKTYPE_MONSTER_SAY)
			else
				player:say("Boss War Arena difficulty level set to: " .. info.name, TALKTYPE_MONSTER_SAY)
			end
			BossWarOtc.sendState(player, false, "Difficulty set to " .. info.name .. ".", "success")
		else
			BossWarOtc.sendState(player, false, "Invalid difficulty.", "error")
		end
	end
	return true
end

bwOpcode:register()

local bwLogin = CreatureEvent("BossWarOtcLogin")
bwLogin:type("login")

function bwLogin.onLogin(player)
	player:registerEvent("BossWarExtendedOpcode")
	return true
end

bwLogin:register()
