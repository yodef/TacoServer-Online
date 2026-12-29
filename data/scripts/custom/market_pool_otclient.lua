-- Market Offer Pool (extended opcode 220)
-- Sends active market_offers snapshot to OTCR so players can browse/filter all offers in one list.

local OPCODE_MARKET_POOL = 220
local MAX_OFFERS = 250
local OFFER_DURATION_SECONDS = 30 * 24 * 60 * 60

local function jsonEscape(str)
	str = tostring(str or "")
	str = str:gsub("\\", "\\\\")
		:gsub('"', '\\"')
		:gsub("\r", "\\r")
		:gsub("\n", "\\n")
		:gsub("\t", "\\t")
	return str
end

local function encodeOfferJson(o)
	return string.format(
		'{"id":%d,"s":%d,"i":%d,"n":"%s","a":%d,"p":%d,"t":%d,"c":%d,"e":%d,"o":"%s"}',
		o.id,
		o.s,
		o.i,
		jsonEscape(o.n),
		o.a,
		o.p,
		o.t,
		o.c,
		o.e,
		jsonEscape(o.o)
	)
end

local function sendMarketPool(player)
	local now = os.time()
	local minCreated = now - OFFER_DURATION_SECONDS
	local query = string.format(
		"SELECT m.id, m.sale, m.itemtype, m.amount, m.created, m.anonymous, m.price, m.tier, p.name " ..
		"FROM market_offers m " ..
		"LEFT JOIN players p ON p.id = m.player_id " ..
		"WHERE m.amount > 0 AND m.created >= %d " ..
		"ORDER BY m.created DESC LIMIT %d",
		minCreated,
		MAX_OFFERS
	)

	local offersJson = {}
	local resultId = db.storeQuery(query)
	if resultId then
		repeat
			local id = result.getNumber(resultId, "id") or 0
			local sale = result.getNumber(resultId, "sale") or 0
			local itemTypeId = result.getNumber(resultId, "itemtype") or 0
			local amount = result.getNumber(resultId, "amount") or 0
			local created = result.getNumber(resultId, "created") or 0
			local anonymous = result.getNumber(resultId, "anonymous") or 0
			local price = result.getNumber(resultId, "price") or 0
			local tier = result.getNumber(resultId, "tier") or 0
			local ownerName = (anonymous == 1) and "Anonymous" or (result.getString(resultId, "name") or "Unknown")

			local it = ItemType(itemTypeId)
			local clientId = it and it:getClientId() or itemTypeId
			local itemName = (it and it:getName() ~= "") and it:getName() or ("Item " .. tostring(itemTypeId))

			offersJson[#offersJson + 1] = encodeOfferJson({
				id = id,
				s = sale,
				i = clientId,
				n = itemName,
				a = amount,
				p = price,
				t = tier,
				c = created,
				e = created + OFFER_DURATION_SECONDS,
				o = ownerName,
			})
		until not result.next(resultId)
		result.free(resultId)
	end

	local payload = '{"action":"pool","offers":[' .. table.concat(offersJson, ",") .. "]}"
	player:sendExtendedOpcode(OPCODE_MARKET_POOL, payload)
end

local marketPoolOpcode = CreatureEvent("MarketPoolOpcode")

function marketPoolOpcode.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE_MARKET_POOL then
		return
	end
	if not player then
		return
	end
	if buffer == "pool" or buffer == "refresh" then
		sendMarketPool(player)
	end
end

marketPoolOpcode:type("extendedopcode")
marketPoolOpcode:register()

local marketPoolLogin = CreatureEvent("MarketPoolLogin")

function marketPoolLogin.onLogin(player)
	player:registerEvent("MarketPoolOpcode")
	return true
end

marketPoolLogin:register()
