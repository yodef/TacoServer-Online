FigurineWorkshop = FigurineWorkshop or {}
FigurineWorkshop.OPCODE = 219

local FIGURINES = {
	[23489] = "Brightlight Figurine",
	[23490] = "Gemlight Figurine",
	[23491] = "Manalight Figurine",
	[23492] = "Blacklight Figurine",
	[23493] = "Bloodlight Figurine",
}

local CRYSTALS = {
	{ id = 29287, name = "Managem Crystal" },
	{ id = 29289, name = "Spirit Crystal" },
	{ id = 29288, name = "Shining Crystal" },
	{ id = 24964, name = "Bloody Crystal" },
	{ id = 39037, name = "Void Crystal" },
}

local RECIPES = {
	{ key = "managem", name = "Managem Crystal", id = 29287, reqs = { { 23491, 1 }, { 22723, 5 } } },
	{ key = "spirit", name = "Spirit Crystal", id = 29289, reqs = { { 23489, 1 }, { 22723, 5 } } },
	{ key = "shining", name = "Shining Crystal", id = 29288, reqs = { { 23490, 1 }, { 22723, 5 } } },
	{ key = "bloody", name = "Bloody Crystal", id = 24964, reqs = { { 23493, 1 }, { 22723, 5 } } },
	{ key = "void", name = "Void Crystal", id = 39037, reqs = { { 23492, 1 }, { 22723, 5 } } },
	{
		key = "rainbow",
		name = "Rainbow Crystal",
		id = 39036,
		reqs = {
			{ 22723, 10 },
			{ 39037, 1 },
			{ 29288, 1 },
			{ 24964, 1 },
			{ 29289, 1 },
			{ 29287, 1 },
		},
	},
}

local RECIPE_BY_KEY = {}
for _, r in ipairs(RECIPES) do
	RECIPE_BY_KEY[r.key] = r
end

local function jsonEscape(s)
	return tostring(s):gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\n', '\\n'):gsub('\r', '')
end

local function jsonEncode(v)
	local t = type(v)
	if t == "nil" then
		return "null"
	elseif t == "boolean" then
		return v and "true" or "false"
	elseif t == "number" then
		return tostring(v)
	elseif t == "string" then
		return '"' .. jsonEscape(v) .. '"'
	elseif t == "table" then
		local isArray = true
		local maxIndex = 0
		for k, _ in pairs(v) do
			if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
				isArray = false
				break
			end
			if k > maxIndex then
				maxIndex = k
			end
		end
		if isArray and maxIndex == #v then
			local parts = {}
			for i = 1, #v do
				parts[i] = jsonEncode(v[i])
			end
			return "[" .. table.concat(parts, ",") .. "]"
		else
			local parts = {}
			for k, val in pairs(v) do
				parts[#parts + 1] = '"' .. jsonEscape(k) .. '":' .. jsonEncode(val)
			end
			return "{" .. table.concat(parts, ",") .. "}"
		end
	end
	return "null"
end

local function parseTier(item)
	local desc = item:getAttribute(ITEM_ATTRIBUTE_DESCRIPTION) or ""
	return tonumber(desc:match("%((%d+)%)")) or 0
end

-- Only collect un-upgraded (Tier 0) figurines from backpack containers.
-- Never touches CONST_SLOT_AMMO or any figurine with Tier >= 1.
local function collectTier0FigurinesInBackpack(player, targetId)
	local found = {}
	local function scan(container)
		if not container or not container:isContainer() then
			return
		end
		for i = 0, container:getSize() - 1 do
			local it = container:getItem(i)
			if it then
				if it:getId() == targetId and parseTier(it) == 0 then
					found[#found + 1] = it
				elseif it:isContainer() then
					scan(it)
				end
			end
		end
	end
	local bp = player:getSlotItem(CONST_SLOT_BACKPACK)
	if bp and bp:isContainer() then
		scan(bp)
	end
	return found
end

local function countAll(player, itemId)
	if FIGURINES[itemId] then
		return #collectTier0FigurinesInBackpack(player, itemId) + (player:getStashItemCount(itemId) or 0)
	end
	return (player:getItemCount(itemId) or 0) + (player:getStashItemCount(itemId) or 0)
end

local function removeAll(player, itemId, amount)
	if FIGURINES[itemId] then
		local found = collectTier0FigurinesInBackpack(player, itemId)
		local takeInv = math.min(#found, amount)
		local takeStash = amount - takeInv
		if takeStash > 0 and (player:getStashItemCount(itemId) or 0) < takeStash then
			return false
		end
		local removedInv = 0
		for i = 1, takeInv do
			if not found[i]:remove(1) then
				if removedInv > 0 then
					player:addItem(itemId, removedInv)
				end
				return false
			end
			removedInv = removedInv + 1
		end
		if takeStash > 0 and not player:removeStashItem(itemId, takeStash) then
			if removedInv > 0 then
				player:addItem(itemId, removedInv)
			end
			return false
		end
		return true
	end
	local inv = player:getItemCount(itemId) or 0
	local takeInv = math.min(inv, amount)
	local takeStash = amount - takeInv
	if takeInv > 0 and not player:removeItem(itemId, takeInv) then
		return false
	end
	if takeStash > 0 and not player:removeStashItem(itemId, takeStash) then
		if takeInv > 0 then
			player:addItem(itemId, takeInv)
		end
		return false
	end
	return true
end

local function collectFigurines(player)
	local list = {}
	local items = {}

	local function scanContainer(container)
		if not container or not container:isContainer() then
			return
		end
		for i = 0, container:getSize() - 1 do
			local it = container:getItem(i)
			if it then
				if FIGURINES[it:getId()] then
					list[#list + 1] = {
						id = it:getId(),
						name = FIGURINES[it:getId()],
						tier = parseTier(it),
						equipped = false,
					}
					items[#items + 1] = { item = it, equipped = false }
				elseif it:isContainer() then
					scanContainer(it)
				end
			end
		end
	end

	local bp = player:getSlotItem(CONST_SLOT_BACKPACK)
	if bp and bp:isContainer() then
		scanContainer(bp)
	end

	return list, items
end

local function applyEquippedBonus(player, tier)
	player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_AMMO, 1015)
	if tier <= 0 or player:isInGhostMode() then
		return
	end
	local condition = Condition(CONDITION_ATTRIBUTES, CONDITIONID_AMMO)
	condition:setParameter(CONDITION_PARAM_SUBID, 1015)
	condition:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTS, 50 * tier)
	condition:setParameter(CONDITION_PARAM_STAT_MAXMANAPOINTS, 50 * tier)
	condition:setParameter(CONDITION_PARAM_STAT_MAGICPOINTS, math.floor(0.5 * tier))
	condition:setParameter(CONDITION_PARAM_SKILL_MELEE, math.floor(0.5 * tier))
	condition:setParameter(CONDITION_PARAM_SKILL_FIST, math.floor(0.5 * tier))
	condition:setParameter(CONDITION_PARAM_SKILL_DISTANCE, math.floor(0.5 * tier))
	condition:setParameter(CONDITION_PARAM_SKILL_SHIELD, math.floor(0.5 * tier))
	condition:setParameter(CONDITION_PARAM_SPEED, 3 * tier)
	condition:setParameter(CONDITION_PARAM_SKILL_CRITICAL_HIT_CHANCE, 10 * tier)
	condition:setParameter(CONDITION_PARAM_SKILL_CRITICAL_HIT_DAMAGE, 100 * tier)
	condition:setParameter(CONDITION_PARAM_SKILL_MANA_LEECH_CHANCE, 20 * tier)
	condition:setParameter(CONDITION_PARAM_SKILL_LIFE_LEECH_CHANCE, 20 * tier)
	condition:setParameter(CONDITION_PARAM_SKILL_LIFE_LEECH_AMOUNT, 50 * tier)
	condition:setParameter(CONDITION_PARAM_SKILL_MANA_LEECH_AMOUNT, 50 * tier)
	condition:setParameter(CONDITION_PARAM_TICKS, -1)
	player:addCondition(condition)
end

function FigurineWorkshop.sendState(player, openWindow, message, messageType)
	local recipeList = {}
	for _, r in ipairs(RECIPES) do
		local canCraft = true
		local tipParts = {}
		local shortText = ""
		for i, req in ipairs(r.reqs) do
			local reqId, reqCount = req[1], req[2]
			local have = countAll(player, reqId)
			local nm = ItemType(reqId):getName()
			if have < reqCount then
				canCraft = false
			end
			tipParts[#tipParts + 1] = string.format("%s: %d/%d", nm, have, reqCount)
		end
		if r.key == "rainbow" then
			shortText = string.format("Tokens %d/10 + 1 of each crystal", countAll(player, 22723))
		else
			local figReq = r.reqs[1]
			shortText = string.format("%s %d/%d + Tokens %d/5",
				ItemType(figReq[1]):getName():gsub(" figurine", ""),
				countAll(player, figReq[1]), figReq[2],
				countAll(player, 22723))
		end
		recipeList[#recipeList + 1] = {
			key = r.key,
			name = r.name,
			id = r.id,
			canCraft = canCraft,
			reqText = shortText,
			tooltip = table.concat(tipParts, "\n"),
		}
	end

	local crystalList = {}
	for _, c in ipairs(CRYSTALS) do
		crystalList[#crystalList + 1] = {
			id = c.id,
			name = c.name,
			have = countAll(player, c.id),
		}
	end

	local figList = collectFigurines(player)

	local payload = {
		open = openWindow == true,
		tokens = countAll(player, 22723),
		recipes = recipeList,
		crystals = crystalList,
		figurines = figList,
		message = message or "",
		messageType = messageType or "info",
	}
	player:sendExtendedOpcode(FigurineWorkshop.OPCODE, jsonEncode(payload))
end

local function handleCraft(player, recipeKey)
	local r = RECIPE_BY_KEY[recipeKey]
	if not r then
		FigurineWorkshop.sendState(player, false, "Invalid recipe.", "error")
		return
	end
	for _, req in ipairs(r.reqs) do
		if countAll(player, req[1]) < req[2] then
			FigurineWorkshop.sendState(player, false, "Missing materials for " .. r.name .. ".", "error")
			return
		end
	end
	local removed = {}
	for _, req in ipairs(r.reqs) do
		if not removeAll(player, req[1], req[2]) then
			for _, prev in ipairs(removed) do
				player:addItem(prev[1], prev[2])
			end
			FigurineWorkshop.sendState(player, false, "Could not consume materials.", "error")
			return
		end
		removed[#removed + 1] = req
	end
	player:addItem(r.id, 1)
	player:getPosition():sendMagicEffect(CONST_ME_FIREATTACK)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You crafted a " .. r.name .. "!")
	FigurineWorkshop.sendState(player, false, "Crafted " .. r.name .. "!", "success")
end

local function handleUpgrade(player, figIdx)
	local list, items = collectFigurines(player)
	local entry = items[figIdx]
	local info = list[figIdx]
	if not entry or not info then
		FigurineWorkshop.sendState(player, false, "Figurine not found. Click Refresh.", "error")
		return
	end
	local tier = info.tier or 0
	if tier >= 25 then
		FigurineWorkshop.sendState(player, false, "Already at MAX Tier 25.", "info")
		return
	end
	local reqCount = (tier < 10) and 1 or 2
	for _, c in ipairs(CRYSTALS) do
		if countAll(player, c.id) < reqCount then
			FigurineWorkshop.sendState(player, false,
				string.format("Need %d of each crystal (missing %s).", reqCount, c.name), "error")
			return
		end
	end
	for _, c in ipairs(CRYSTALS) do
		removeAll(player, c.id, reqCount)
	end
	local newTier = tier + 1
	entry.item:setAttribute(ITEM_ATTRIBUTE_DESCRIPTION, "Legendary Tier (" .. newTier .. ").")
	if entry.equipped then
		applyEquippedBonus(player, newTier)
	end
	player:getPosition():sendMagicEffect(CONST_ME_ORANGE_ENERGY_SPARK)
	player:sendTextMessage(MESSAGE_EVENT_ADVANCE,
		string.format("Your %s has been upgraded to Legendary Tier %d!", info.name, newTier))
	FigurineWorkshop.sendState(player, false,
		string.format("Upgraded %s to Tier %d!", info.name, newTier), "success")
end

local opcodeEvent = CreatureEvent("FigurineWorkshopExtendedOpcode")
function opcodeEvent.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= FigurineWorkshop.OPCODE then
		return
	end
	if buffer == "open" then
		FigurineWorkshop.sendState(player, true)
	elseif buffer:sub(1, 6) == "craft:" then
		handleCraft(player, buffer:sub(7))
	elseif buffer:sub(1, 8) == "upgrade:" then
		local idx = tonumber(buffer:sub(9))
		if idx then
			handleUpgrade(player, idx)
		end
	end
end
opcodeEvent:register()

local loginEvent = CreatureEvent("FigurineWorkshopLogin")
function loginEvent.onLogin(player)
	player:registerEvent("FigurineWorkshopExtendedOpcode")
	return true
end
loginEvent:register()

local talk = TalkAction("!figurines")
function talk.onSay(player, words, param)
	FigurineWorkshop.sendState(player, true)
	return true
end
talk:separator(" ")
talk:groupType("normal")
talk:register()
