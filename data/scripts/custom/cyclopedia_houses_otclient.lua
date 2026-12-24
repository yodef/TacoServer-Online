-- Cyclopedia Houses Bridge for OTClient Redemption (ExtendedOpcode 212)
local OPCODE_CYCLOPEDIA_HOUSES = 212
local ownerNameCache = {}

local function jsonEscape(s)
	s = tostring(s or "")
	s = s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "")
	return s
end

local function resolveOwnerName(guid)
	if not guid or guid <= 0 then
		return ""
	end
	local online = Player(guid)
	if online then
		ownerNameCache[guid] = online:getName()
		return ownerNameCache[guid]
	end
	if ownerNameCache[guid] then
		return ownerNameCache[guid]
	end
	local res = db.storeQuery("SELECT `name` FROM `players` WHERE `id` = " .. tonumber(guid) .. " LIMIT 1")
	if res then
		local name = Result.getString(res, "name") or ""
		Result.free(res)
		ownerNameCache[guid] = name
		return name
	end
	return ""
end

local function isOtcClient(player)
	if not player then return false end
	local client = player:getClient()
	return client and client.os and client.os >= CLIENTOS_OTCLIENT_LINUX
end

local function handleHouseRequest(player, townFilter)
	if not isOtcClient(player) then
		return
	end
	local playerGuid = player:getGuid()
	local filterLower = (townFilter or ""):lower()
	local ownOnly = (filterLower == "" or filterLower == "own houses")

	local houses = Game.getHouses() or {}
	local out = {}
	for _, house in ipairs(houses) do
		local ownerGuid = house:getOwnerGuid() or 0
		local town = house:getTown()
		local townName = town and town:getName() or ""
		local match = false
		if ownOnly then
			match = (ownerGuid == playerGuid and playerGuid > 0)
		else
			match = (townName:lower() == filterLower)
		end

		if match then
			local hName = house:getName() or ("House #" .. tostring(house:getId()))
			local isGh = hName:lower():find("guildhall", 1, true) ~= nil
			local rented = (ownerGuid > 0)
			local exitPos = house:getExitPosition()
			table.insert(out, {
				id = house:getId(),
				name = hName,
				rent = house:getRent() or 0,
				price = house:getPrice() or 0,
				beds = house:getBedCount() or 0,
				sqm = house:getTileCount() or 0,
				gh = isGh,
				rented = rented,
				state = rented and 2 or 0,
				owner = rented and resolveOwnerName(ownerGuid) or "",
				isYourOwner = (ownerGuid == playerGuid and playerGuid > 0),
				town = townName,
				x = exitPos and exitPos.x or 0,
				y = exitPos and exitPos.y or 0,
				z = exitPos and exitPos.z or 7,
			})
		end
	end

	table.sort(out, function(a, b) return a.name < b.name end)

	local parts = {}
	for i = 1, #out do
		local h = out[i]
		parts[i] = string.format(
			'{"id":%d,"name":"%s","rent":%d,"price":%d,"beds":%d,"sqm":%d,"gh":%s,"rented":%s,"state":%d,"owner":"%s","isYourOwner":%s,"town":"%s","x":%d,"y":%d,"z":%d}',
			h.id, jsonEscape(h.name), h.rent, h.price, h.beds, h.sqm,
			h.gh and "true" or "false",
			h.rented and "true" or "false",
			h.state, jsonEscape(h.owner),
			h.isYourOwner and "true" or "false",
			jsonEscape(h.town),
			h.x, h.y, h.z
		)
	end
	local payload = '{"action":"list","town":"' .. jsonEscape(townFilter or "") .. '","houses":[' .. table.concat(parts, ",") .. ']}'
	player:sendExtendedOpcode(OPCODE_CYCLOPEDIA_HOUSES, payload)
end

local housesOpcode = CreatureEvent("CyclopediaHousesOpcode")
function housesOpcode.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE_CYCLOPEDIA_HOUSES then
		return true
	end
	if type(buffer) ~= "string" then
		return true
	end
	local action = buffer:match('"action"%s*:%s*"([^"]*)"')
	if action == "list" then
		local town = buffer:match('"town"%s*:%s*"([^"]*)"') or ""
		handleHouseRequest(player, town)
	end
	return true
end
housesOpcode:register()

local housesLogin = CreatureEvent("CyclopediaHousesLogin")
function housesLogin.onLogin(player)
	player:registerEvent("CyclopediaHousesOpcode")
	return true
end
housesLogin:register()
