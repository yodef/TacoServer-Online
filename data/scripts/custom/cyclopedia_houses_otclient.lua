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

local function ensureBidsTable()
	db.query([[
		CREATE TABLE IF NOT EXISTS `custom_house_bids` (
			`house_id` INT UNSIGNED NOT NULL PRIMARY KEY,
			`bidder` INT UNSIGNED NOT NULL DEFAULT 0,
			`bidder_name` VARCHAR(255) NOT NULL DEFAULT '',
			`highest_bid` BIGINT UNSIGNED NOT NULL DEFAULT 0,
			`internal_bid` BIGINT UNSIGNED NOT NULL DEFAULT 0,
			`bid_end_date` BIGINT UNSIGNED NOT NULL DEFAULT 0,
			`state` TINYINT UNSIGNED NOT NULL DEFAULT 0
		) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
	]])
end

ensureBidsTable()

-- One-time seed from existing houses bids that may still be in MySQL
db.query([[
	INSERT IGNORE INTO `custom_house_bids` (`house_id`, `bidder`, `bidder_name`, `highest_bid`, `internal_bid`, `bid_end_date`, `state`)
	SELECT `id`, `bidder`, `bidder_name`, `highest_bid`, `internal_bid`, `bid_end_date`, `state`
	FROM `houses`
	WHERE `owner` = 0 AND `bidder` > 0 AND `bid_end_date` > 0
]])

local function saveHouseBid(houseId, bidder, bidderName, highestBid, internalBid, bidEndDate, state)
	local escName = db.escapeString(bidderName or "")
	db.query(string.format(
		"REPLACE INTO `custom_house_bids` (`house_id`, `bidder`, `bidder_name`, `highest_bid`, `internal_bid`, `bid_end_date`, `state`) VALUES (%d, %d, %s, %d, %d, %d, %d)",
		houseId, bidder, escName, highestBid, internalBid, bidEndDate, state or 0
	))
	db.query(string.format(
		"UPDATE `houses` SET `bidder` = %d, `bidder_name` = %s, `highest_bid` = %d, `internal_bid` = %d, `bid_end_date` = %d, `state` = %d WHERE `id` = %d",
		bidder, escName, highestBid, internalBid, bidEndDate, state or 0, houseId
	))
end

local function clearHouseBid(houseId)
	db.query("DELETE FROM `custom_house_bids` WHERE `house_id` = " .. tonumber(houseId))
	db.query("UPDATE `houses` SET `bidder` = 0, `bidder_name` = '', `highest_bid` = 0, `internal_bid` = 0, `bid_end_date` = 0 WHERE `id` = " .. tonumber(houseId) .. " AND `owner` = 0")
end

local function getPlayerBankBalance(guid)
	local p = Player(guid)
	if p then
		return p:getBankBalance() or 0, p
	end
	local res = db.storeQuery("SELECT `balance` FROM `players` WHERE `id` = " .. tonumber(guid) .. " LIMIT 1")
	if res then
		local bal = Result.getNumber(res, "balance") or 0
		Result.free(res)
		return bal, nil
	end
	return 0, nil
end

local function deductPlayerBankBalance(guid, amount, onlinePlayer)
	if onlinePlayer then
		onlinePlayer:setBankBalance(math.max(0, (onlinePlayer:getBankBalance() or 0) - amount))
	else
		db.query(string.format("UPDATE `players` SET `balance` = GREATEST(0, `balance` - %d) WHERE `id` = %d", amount, guid))
	end
end

local function settleExpiredHouseBids()
	local res = db.storeQuery("SELECT `house_id`, `bidder`, `bidder_name`, `highest_bid`, `internal_bid`, `bid_end_date`, `state` FROM `custom_house_bids`")
	if not res then
		return
	end
	local rows = {}
	repeat
		table.insert(rows, {
			houseId = Result.getNumber(res, "house_id"),
			bidder = Result.getNumber(res, "bidder") or 0,
			bidderName = Result.getString(res, "bidder_name") or "",
			highestBid = Result.getNumber(res, "highest_bid") or 0,
			internalBid = Result.getNumber(res, "internal_bid") or 0,
			bidEndDate = Result.getNumber(res, "bid_end_date") or 0,
			state = Result.getNumber(res, "state") or 0,
		})
	until not Result.next(res)
	Result.free(res)

	local now = os.time()
	for _, r in ipairs(rows) do
		local house = House(r.houseId)
		if not house or r.bidder <= 0 then
			clearHouseBid(r.houseId)
		elseif (house:getOwnerGuid() or 0) > 0 then
			db.query("DELETE FROM `custom_house_bids` WHERE `house_id` = " .. tonumber(r.houseId))
		elseif r.bidEndDate > 0 and now >= r.bidEndDate then
			local cost = (r.highestBid or 0) + (house:getRent() or 0)
			local bal, online = getPlayerBankBalance(r.bidder)
			if bal >= cost then
				deductPlayerBankBalance(r.bidder, cost, online)
				house:setHouseOwner(r.bidder)
				db.query("DELETE FROM `custom_house_bids` WHERE `house_id` = " .. tonumber(r.houseId))
				local msg = string.format("[House Auction] Congratulations! You won %s for %d gold (%d bid + %d rent).", house:getName(), cost, r.highestBid, house:getRent() or 0)
				if online then
					online:sendTextMessage(MESSAGE_EVENT_ADVANCE, msg)
				end
				logger.info("[HouseAuction] Awarded house {} ({}) to {} (GUID {}) for {} gp", r.houseId, house:getName(), r.bidderName, r.bidder, cost)
			else
				clearHouseBid(r.houseId)
				if online then
					online:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("[House Auction] You lost your bid on %s due to insufficient bank balance (%d gold required).", house:getName(), cost))
				end
				logger.info("[HouseAuction] Cancelled expired bid on house {} ({}) for {} (GUID {}): insufficient balance {} < {}", r.houseId, house:getName(), r.bidderName, r.bidder, bal, cost)
			end
		else
			-- Keep houses table synced for website/display even after server save overwrites it
			db.query(string.format(
				"UPDATE `houses` SET `bidder` = %d, `bidder_name` = %s, `highest_bid` = %d, `internal_bid` = %d, `bid_end_date` = %d, `state` = %d WHERE `id` = %d AND `owner` = 0",
				r.bidder, db.escapeString(r.bidderName), r.highestBid, r.internalBid, r.bidEndDate, r.state or 0, r.houseId
			))
		end
	end
end

local function loadAuctionInfoMap()
	local map = {}
	local res = db.storeQuery("SELECT `house_id` AS `id`, `bidder`, `bidder_name`, `highest_bid`, `internal_bid`, `bid_end_date`, `state` FROM `custom_house_bids` WHERE `bidder` > 0")
	if not res then
		return map
	end
	repeat
		local hid = Result.getNumber(res, "id")
		map[hid] = {
			bidder = Result.getNumber(res, "bidder") or 0,
			bidderName = Result.getString(res, "bidder_name") or "",
			highestBid = Result.getNumber(res, "highest_bid") or 0,
			internalBid = Result.getNumber(res, "internal_bid") or 0,
			bidEndDate = Result.getNumber(res, "bid_end_date") or 0,
			state = Result.getNumber(res, "state") or 0,
		}
	until not Result.next(res)
	Result.free(res)
	return map
end

local function handleHouseRequest(player, townFilter)
	if not isOtcClient(player) then
		return
	end
	local playerGuid = player:getGuid()
	local playerLevel = player:getLevel()
	local minBuyLevel = configManager.getNumber(configKeys.HOUSE_BUY_LEVEL) or 100
	local filterLower = (townFilter or ""):lower()
	local ownOnly = (filterLower == "" or filterLower == "own houses")

	local auctionMap = loadAuctionInfoMap()
	local playerBiddingHouseId = 0
	for hid, a in pairs(auctionMap) do
		if a.bidder == playerGuid and playerGuid > 0 and a.state == 0 then
			playerBiddingHouseId = hid
			break
		end
	end

	local houses = Game.getHouses() or {}
	local out = {}
	for _, house in ipairs(houses) do
		local hid = house:getId()
		local ownerGuid = house:getOwnerGuid() or 0
		local auc = auctionMap[hid]
		local town = house:getTown()
		local townName = town and town:getName() or ""
		local isBidder = (auc and auc.bidder == playerGuid and playerGuid > 0) or false
		local match = false
		if ownOnly then
			match = (ownerGuid == playerGuid and playerGuid > 0) or isBidder
		else
			match = (townName:lower() == filterLower)
		end

		if match then
			local hName = house:getName() or ("House #" .. tostring(hid))
			local isGh = hName:lower():find("guildhall", 1, true) ~= nil
			local rented = (ownerGuid > 0)
			local exitPos = house:getExitPosition()
			local hasBid = (not rented) and auc ~= nil and (auc.bidder > 0) and (auc.bidEndDate > 0)
			local bidName = hasBid and (auc.bidderName ~= "" and auc.bidderName or resolveOwnerName(auc.bidder)) or ""
			local highestBid = hasBid and auc.highestBid or 0
			local bidEnd = hasBid and auc.bidEndDate or 0
			local bidHolderLimit = (hasBid and isBidder) and auc.internalBid or 0

			local canBid = 0
			if rented then
				canBid = 1
			elseif playerLevel < minBuyLevel then
				canBid = 1
			elseif playerBiddingHouseId > 0 and playerBiddingHouseId ~= hid then
				canBid = 11
			end

			table.insert(out, {
				id = hid,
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
				canBid = canBid,
				hasBid = hasBid,
				isYourBid = isBidder and hasBid,
				bidName = bidName,
				highestBid = highestBid,
				bidEnd = bidEnd,
				bidHolderLimit = bidHolderLimit,
			})
		end
	end

	table.sort(out, function(a, b) return a.name < b.name end)

	local parts = {}
	for i = 1, #out do
		local h = out[i]
		parts[i] = string.format(
			'{"id":%d,"name":"%s","rent":%d,"price":%d,"beds":%d,"sqm":%d,"gh":%s,"rented":%s,"state":%d,"owner":"%s","isYourOwner":%s,"town":"%s","x":%d,"y":%d,"z":%d,"canBid":%d,"hasBid":%s,"isYourBid":%s,"bidName":"%s","highestBid":%d,"bidEnd":%d,"bidHolderLimit":%d}',
			h.id, jsonEscape(h.name), h.rent, h.price, h.beds, h.sqm,
			h.gh and "true" or "false",
			h.rented and "true" or "false",
			h.state, jsonEscape(h.owner),
			h.isYourOwner and "true" or "false",
			jsonEscape(h.town),
			h.x, h.y, h.z,
			h.canBid,
			h.hasBid and "true" or "false",
			h.isYourBid and "true" or "false",
			jsonEscape(h.bidName),
			h.highestBid, h.bidEnd, h.bidHolderLimit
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
	elseif action == "bid" then
		local houseId = tonumber(buffer:match('"houseId"%s*:%s*(%d+)')) or 0
		local value = tonumber(buffer:match('"value"%s*:%s*(%d+)')) or 0
		local town = buffer:match('"town"%s*:%s*"([^"]*)"') or ""
		if houseId <= 0 or value <= 0 then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "Invalid bid parameters.")
			return true
		end
		local house = House(houseId)
		if not house then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "House not found.")
			return true
		end
		if (house:getOwnerGuid() or 0) > 0 then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "This house is already owned.")
			return true
		end
		local minBuyLevel = configManager.getNumber(configKeys.HOUSE_BUY_LEVEL) or 100
		if player:getLevel() < minBuyLevel then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You need at least level %d to bid on a house.", minBuyLevel))
			return true
		end
		local playerGuid = player:getGuid()
		local rent = house:getRent() or 0
		local aucMap = loadAuctionInfoMap()
		for hid, a in pairs(aucMap) do
			if a.bidder == playerGuid and hid ~= houseId and a.state == 0 then
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You already have an active bid on another house.")
				return true
			end
		end
		local cur = aucMap[houseId]
		local curHighest = (cur and cur.highestBid) or 0
		local curInternal = (cur and cur.internalBid) or 0
		local curBidder = (cur and cur.bidder) or 0
		if curBidder ~= playerGuid and value <= curHighest then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Your bid must be higher than %d gold.", curHighest))
			return true
		end
		if player:getBankBalance() < (value + rent) then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("You need %d gold in your bank account (bid + first month rent).", value + rent))
			return true
		end
		local now = os.time()
		local daysToClose = (configKeys.DAYS_TO_CLOSE_BID and configManager.getNumber(configKeys.DAYS_TO_CLOSE_BID)) or 1
		if daysToClose < 1 then daysToClose = 1 end
		local bidEnd = (cur and cur.bidEndDate and cur.bidEndDate > now) and cur.bidEndDate or (now + daysToClose * 86400)
		local newHighest = curHighest
		local newBidder = playerGuid
		local newBidderName = player:getName()
		local newInternal = value
		if curBidder == 0 then
			newHighest = 1
		elseif curBidder == playerGuid then
			if value < curHighest then
				player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You cannot lower your bid below the current highest bid.")
				return true
			end
			newHighest = curHighest
		elseif value <= curInternal then
			newHighest = value
			newBidder = curBidder
			newBidderName = cur.bidderName
			newInternal = curInternal
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You have been outbid by the current bidder's maximum limit.")
		else
			newHighest = curInternal + 1
		end
		saveHouseBid(houseId, newBidder, newBidderName, newHighest, newInternal, bidEnd, 0)
		if newBidder == playerGuid then
			player:sendTextMessage(MESSAGE_EVENT_ADVANCE, string.format("Your bid limit of %d gold on %s has been placed!", value, house:getName()))
		end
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

local houseAuctionSettler = GlobalEvent("HouseAuctionSettler")
function houseAuctionSettler.onThink(interval)
	settleExpiredHouseBids()
	return true
end
houseAuctionSettler:interval(60000)
houseAuctionSettler:register()

local houseAuctionStartup = GlobalEvent("HouseAuctionStartup")
function houseAuctionStartup.onStartup()
	addEvent(function()
		settleExpiredHouseBids()
	end, 3000)
	return true
end
houseAuctionStartup:register()
