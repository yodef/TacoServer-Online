-- Supreme Cube Hybrid Fast Travel (Extended Opcode 223)
-- Cities support Temple / Depot / Boat. Special locations teleport directly.

local OPCODE_TRAVEL = 223
local PRICE = 100
local COOLDOWN_STORAGE = 15002
local COOLDOWN_SECONDS = 3

local DESTINATIONS = {
	-- Cities (Temple / Depot / Boat)
	{ id = "thais", name = "Thais", type = "city",
		temple = { 32369, 32241, 7 }, depot = { 32346, 32222, 7 }, boat = { 32310, 32210, 6 } },
	{ id = "abdendriel", name = "Ab'Dendriel", type = "city",
		temple = { 32732, 31634, 7 }, depot = { 32680, 31687, 7 }, boat = { 32734, 31668, 6 } },
	{ id = "ankrahmun", name = "Ankrahmun", type = "city",
		temple = { 33194, 32853, 8 }, depot = { 33128, 32820, 7 }, boat = { 33092, 32883, 6 } },
	{ id = "carlin", name = "Carlin", type = "city",
		temple = { 32360, 31782, 7 }, depot = { 32336, 31783, 7 }, boat = { 32387, 31820, 6 } },
	{ id = "darashia", name = "Darashia", type = "city",
		temple = { 33213, 32454, 1 }, depot = { 33214, 32402, 7 }, boat = { 33289, 32481, 6 } },
	{ id = "edron", name = "Edron", type = "city",
		temple = { 33217, 31814, 8 }, depot = { 33177, 31818, 7 }, boat = { 33175, 31764, 6 } },
	{ id = "farmine", name = "Farmine", type = "city",
		temple = { 33023, 31521, 11 }, depot = { 33006, 31507, 11 }, boat = { 32983, 31539, 1 } },
	{ id = "issavi", name = "Issavi", type = "city",
		temple = { 33921, 31477, 5 }, depot = { 33921, 31492, 5 }, boat = { 33900, 31463, 6 } },
	{ id = "kazordoon", name = "Kazordoon", type = "city",
		temple = { 32649, 31925, 11 }, depot = { 32631, 31902, 11 }, boat = { 32660, 31957, 15 } },
	{ id = "krailos", name = "Krailos", type = "city",
		temple = { 33657, 31665, 8 }, depot = { 33655, 31643, 8 }, boat = { 33492, 31712, 6 } },
	{ id = "liberty_bay", name = "Liberty Bay", type = "city",
		temple = { 32317, 32826, 7 }, depot = { 32340, 32833, 7 }, boat = { 32285, 32892, 6 } },
	{ id = "marapur", name = "Marapur", type = "city",
		temple = { 33797, 32755, 5 }, depot = { 33809, 32766, 5 }, boat = { 33806, 32767, 7 } },
	{ id = "port_hope", name = "Port Hope", type = "city",
		temple = { 32594, 32745, 7 }, depot = { 32629, 32743, 7 }, boat = { 32527, 32784, 6 } },
	{ id = "rathleton", name = "Rathleton", type = "city",
		temple = { 33594, 31899, 6 }, depot = { 33592, 31906, 6 }, boat = { 33479, 31985, 7 } },
	{ id = "roshamuul", name = "Roshamuul", type = "city",
		temple = { 33513, 32363, 6 }, depot = { 33520, 32368, 6 }, boat = { 33494, 32567, 7 } },
	{ id = "svargrond", name = "Svargrond", type = "city",
		temple = { 32212, 31132, 7 }, depot = { 32240, 31134, 7 }, boat = { 32341, 31108, 6 } },
	{ id = "venore", name = "Venore", type = "city",
		temple = { 32957, 32076, 7 }, depot = { 32914, 32075, 6 }, boat = { 32954, 32022, 6 } },
	{ id = "yalahar", name = "Yalahar", type = "city",
		temple = { 32787, 31276, 7 }, depot = { 32787, 31249, 7 }, boat = { 32816, 31272, 6 } },

	-- Special locations (direct TP)
	{ id = "boss_hub", name = "Boss Hub", type = "special", pos = { 32160, 32302, 7 } },
	{ id = "adventurers_guild", name = "Adventurer's Guild", type = "special", pos = { 32208, 32294, 7 } },
	{ id = "soulpit", name = "Soulpit", type = "special", pos = { 32349, 31033, 3 } },
	{ id = "feyrist", name = "Feyrist", type = "special", pos = { 33490, 32221, 7 } },
	{ id = "gray_beach", name = "Gray Beach", type = "special", pos = { 33447, 31323, 9 } },
}

local DEST_BY_ID = {}
for _, d in ipairs(DESTINATIONS) do
	DEST_BY_ID[d.id] = d
end

local function jsonEscape(str)
	str = tostring(str or "")
	return str:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\r", "\\r"):gsub("\n", "\\n")
end

local function canUseCube(player)
	if not player then return false end
	local inPz = player:getTile() and player:getTile():hasFlag(TILESTATE_PROTECTIONZONE)
	local inFight = player:isPzLocked() or player:getCondition(CONDITION_INFIGHT, CONDITIONID_DEFAULT)
	if not inPz and inFight then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You can't use this when you're in a fight.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end
	if getTileInfo(player:getPosition()).nologout then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You can't use this when you are inside a boss room.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end
	if not player:isPremium() then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You need active premium time to use this item.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end
	if player:getMoney() + player:getBankBalance() < PRICE then
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You don't have enough money.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end
	if player:getStorageValue(COOLDOWN_STORAGE) > os.time() then
		local rem = player:getStorageValue(COOLDOWN_STORAGE) - os.time()
		player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Supreme cube is in cooldown: " .. rem .. " seconds.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false
	end
	return true
end

local function posJson(t)
	if not t then return "null" end
	return string.format('[%d,%d,%d]', t[1], t[2], t[3])
end

local function sendOpenPayload(player)
	local parts = {}
	for _, d in ipairs(DESTINATIONS) do
		if d.type == "city" then
			parts[#parts + 1] = string.format(
				'{"id":"%s","name":"%s","type":"city","temple":%s,"depot":%s,"boat":%s}',
				jsonEscape(d.id), jsonEscape(d.name),
				posJson(d.temple), posJson(d.depot), posJson(d.boat)
			)
		else
			parts[#parts + 1] = string.format(
				'{"id":"%s","name":"%s","type":"special","pos":%s}',
				jsonEscape(d.id), jsonEscape(d.name), posJson(d.pos)
			)
		end
	end
	local house = player:getHouse()
	if house then
		local hp = house:getExitPosition()
		if hp then
			parts[#parts + 1] = string.format(
				'{"id":"house","name":"My House","type":"special","pos":[%d,%d,%d]}',
				hp.x, hp.y, hp.z
			)
		end
	end
	local payload = string.format('{"action":"open","price":%d,"dests":[%s]}', PRICE, table.concat(parts, ","))
	player:sendExtendedOpcode(OPCODE_TRAVEL, payload)
end

local function handleTravel(player, destId, point)
	if not canUseCube(player) then
		return
	end
	local targetPos = nil
	local label = ""
	if destId == "house" then
		local house = player:getHouse()
		if not house then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You don't have a house.")
			player:getPosition():sendMagicEffect(CONST_ME_POFF)
			return
		end
		targetPos = house:getExitPosition()
		label = "your house"
	else
		local d = DEST_BY_ID[destId]
		if not d then
			return
		end
		if d.type == "city" then
			local pt = d[point] or d.temple
			if not pt then return end
			targetPos = Position(pt[1], pt[2], pt[3])
			local ptLabel = (point == "depot" and "Depot") or (point == "boat" and "Boat") or "Temple"
			label = d.name .. " " .. ptLabel
		else
			targetPos = Position(d.pos[1], d.pos[2], d.pos[3])
			label = d.name
		end
	end

	player:getPosition():sendMagicEffect(201)
	player:teleportTo(targetPos, true)
	player:removeMoneyBank(PRICE)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Welcome to " .. label .. "!")
	player:getPosition():sendMagicEffect(CONST_ME_TELEPORT)
	player:setStorageValue(COOLDOWN_STORAGE, os.time() + COOLDOWN_SECONDS)
	player:sendExtendedOpcode(OPCODE_TRAVEL, '{"action":"ok"}')
end

_G.TacoSupremeCube = {
	open = function(player)
		if not canUseCube(player) then
			return false
		end
		sendOpenPayload(player)
		return true
	end,
}

local travelOpcode = CreatureEvent("TacoTravelOpcode")
function travelOpcode.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE_TRAVEL or not player or not buffer then
		return
	end
	local parts = {}
	for p in string.gmatch(buffer, "[^|]+") do
		table.insert(parts, p)
	end
	if parts[1] == "travel" then
		handleTravel(player, parts[2] or "", parts[3] or "temple")
	end
end
travelOpcode:type("extendedopcode")
travelOpcode:register()

local travelLogin = CreatureEvent("TacoTravelLogin")
function travelLogin.onLogin(player)
	player:registerEvent("TacoTravelOpcode")
	return true
end
travelLogin:register()
