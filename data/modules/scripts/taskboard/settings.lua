return function(api)
	api.packet = {
		clientTaskboard = 0x5F,
		serverTaskboard = 0x5B,
		clientSoulpit = 0xBA,
		serverSoulpit = 0xBA,
		resourceBalance = 0xEE,
		serverClientEvent = 0x75,
	}

	api.clientEvent = {
		bountyTaskFinished = 11,
		weeklyTaskSpecificCreatureFinished = 12,
	}

	api.window = {
		bounty = 0x00,
		weekly = 0x01,
		shop = 0x02,
	}

	api.action = {
		openBounty = 0x00,
		openWeekly = 0x01,
		chooseBountyDifficulty = 0x02,
		rerollBounty = 0x03,
		claimDailyReroll = 0x04,
		selectBounty = 0x05,
		claimBounty = 0x06,
		upgradeTalisman = 0x07,
		deliverWeeklyItem = 0x08,
		chooseWeeklyDifficulty = 0x09,
		openShop = 0x0A,
		buyShopOffer = 0x0B,
		unlockPreference = 0x0C,
		clearPreferred = 0x0D,
		clearUnwanted = 0x0E,
		assignPreferred = 0x0F,
		assignUnwanted = 0x10,
	}

	api.difficulty = {
		beginner = 0,
		adept = 1,
		expert = 2,
		master = 3,
	}

	api.taskState = {
		notSelected = 0,
		selected = 1,
		completed = 2,
	}

	api.taskKind = {
		normal = 0,
		silver = 1,
		gold = 2,
	}

	api.offerKind = {
		item = 0,
		mount = 1,
		outfit = 2,
		decoration = 3,
		wheelBonus = 4,
	}

	api.offerState = {
		available = 0,
		notAvailable = 1,
		notEnoughPoints = 2,
		requiresBaseOutfit = 3,
		bought = 4,
	}

	api.rerollState = {
		available = 0,
		claimed = 1,
		limitReached = 2,
	}

	api.resource = {
		bountyPoints = 0x56,
		taskHuntingPoints = 0x32,
		soulseals = 0x57,
	}

	api.creatureIcon = {
		weeklyTaskMonster = 8,
		bountyTaskMonster = 9,
	}

	function api.toFiniteNumber(value, fallback)
		value = tonumber(value)
		if value == nil or value ~= value or value == math.huge or value == -math.huge then
			return fallback
		end
		return value
	end

	local function clamp(value, minimum, maximum)
		value = tonumber(value)
		if value == nil or value ~= value then
			return minimum
		end
		if value < minimum then
			return minimum
		end
		if value > maximum then
			return maximum
		end
		return math.floor(value)
	end

	api.clampByte = function(value)
		return clamp(value, 0, 0xFF)
	end

	api.clampU16 = function(value)
		return clamp(value, 0, 0xFFFF)
	end

	api.clampU32 = function(value)
		return clamp(value, 0, 0xFFFFFFFF)
	end

	api.config = {
		enabled = true,
		runtimeDiagnostics = true,
		stateScope = "task-board",
		stateVersion = 1,
		preferenceSlots = 5,
		experienceMultiplier = 15,
		bounty = {
			slotCount = 3,
			maxDailyRerolls = 10,
			rerollCooldownSeconds = 24 * 60 * 60,
			goldTaskChance = 5,
			silverTaskChance = 10,
			preferredRaceChance = 15,
			unwantedRaceSkipChance = 15,
			preferenceClearCost = 10,
			preferenceUnlockBaseCost = 300,
		},
		upgrades = {
			maxLevel = 355,
			baseCost = 5,
			costPerLevel = 12,
		},
		wheel = {
			maximumMultiplier = 50,
		},
		talisman = {
			itemId = 51978,
			damageActivationChance = 15,
			lifeLeechActivationChance = 10,
		},
		weekly = {
			baseAnyCreatureKills = 1000,
			killSlots = 5,
			expandedKillSlots = 8,
			itemSlots = 6,
			expandedItemSlots = 9,
			killCompletionPoints = 25,
			itemCompletionPoints = 75,
			completionSeals = 1,
		},
		-- This is deliberately a small, local default catalog. Servers can extend
		-- it without changing packet writers or purchase logic.
		weeklyItems = {
			{ id = 3031, min = 50, max = 250 }, -- gold coin
			{ id = 22722, min = 20, max = 60 }, -- copper token
			{ id = 22516, min = 5, max = 15 }, -- silver token
			{ id = 22721, min = 1, max = 5 }, -- gold token
		},
		-- Only item and wheel offers are enabled by default so a fresh server does
		-- not promise mount/outfit ids that its own data pack may not contain.
		shopOffers = {
			-- Bounty Equipment & Trinket
			{
				kind = 0,
				id = 51978,
				name = "Bounty Talisman",
				description = "Official Task Board trinket (extra slot). Upgrade it in the Bounty tab using Bounty Points.",
				price = 2000,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 34080,
				name = "Bounty Ring",
				description = "Equip while hunting active !task monsters for offensive task bonuses.",
				price = 1500,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 31268,
				name = "Bounty Amulet",
				description = "Equip while hunting active !task monsters for defensive wards, paralysis & fear immunity.",
				price = 2000,
				deliverToBackpack = true,
			},

			-- Bounty Ring Upgrades (dynamic levels & prices matching !task)
			{
				kind = 0,
				id = 34080,
				name = "Bounty Ring: Task Damage",
				description = "Increases damage dealt to your active task monsters.",
				price = 100,
				customUpgrade = { target = "ring", key = "damage" },
			},
			{
				kind = 0,
				id = 34080,
				name = "Bounty Ring: Task Critical Chance",
				description = "Chance to deal a critical strike (+50% damage) on your active task monsters.",
				price = 200,
				customUpgrade = { target = "ring", key = "critical" },
			},
			{
				kind = 0,
				id = 34080,
				name = "Bounty Ring: Task Life Leech",
				description = "Heals you for a percentage of damage dealt to your active task monsters.",
				price = 150,
				customUpgrade = { target = "ring", key = "leech" },
			},
			{
				kind = 0,
				id = 34080,
				name = "Bounty Ring: Task Loot Bonus",
				description = "Chance for extra loot drop rolls from your active task monsters.",
				price = 300,
				customUpgrade = { target = "ring", key = "loot" },
			},
			{
				kind = 0,
				id = 34080,
				name = "Bounty Ring: Task & Bestiary Double Kill",
				description = "Chance to count 2 kills instead of 1 towards active Task and Bestiary.",
				price = 250,
				customUpgrade = { target = "ring", key = "bestiary" },
			},

			-- Bounty Amulet Upgrades (dynamic levels & prices matching !task)
			{
				kind = 0,
				id = 31268,
				name = "Bounty Amulet: Task Physical Ward",
				description = "Reduces physical damage taken from your active task monsters.",
				price = 100,
				customUpgrade = { target = "amulet", key = "defense" },
			},
			{
				kind = 0,
				id = 31268,
				name = "Bounty Amulet: Task Elemental Ward",
				description = "Reduces all elemental/magical damage taken from your active task monsters.",
				price = 150,
				customUpgrade = { target = "amulet", key = "elemental" },
			},
			{
				kind = 0,
				id = 31268,
				name = "Bounty Amulet: Haste Ward",
				description = "Increases your movement speed while wearing the Bounty Amulet.",
				price = 100,
				customUpgrade = { target = "amulet", key = "speed" },
			},
			{
				kind = 0,
				id = 31268,
				name = "Bounty Amulet: Paralysis Immunity",
				description = "Grants 100% immunity to paralysis effects while wearing the Bounty Amulet.",
				price = 1500,
				customUpgrade = { target = "amulet", key = "paralysis" },
			},
			{
				kind = 0,
				id = 31268,
				name = "Bounty Amulet: Fear Immunity",
				description = "Grants 100% immunity to fear effects while wearing the Bounty Amulet.",
				price = 1500,
				customUpgrade = { target = "amulet", key = "fear" },
			},

			-- Special Rewards & Consumables (migrated from Walter Jaeger)
			{
				kind = 0,
				id = 14758,
				name = "Tibia Coin Scroll",
				description = "Use this scroll to redeem Tibia Coins.",
				price = 6000,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 22723,
				count = 100,
				name = "100 Platinum Tokens",
				description = "Bundle of 100 Platinum Tokens for Boss War Arena and special exchanges.",
				price = 5000,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 8778,
				name = "Addon Doll",
				description = "Use this doll to unlock outfits and addons.",
				price = 3000,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 16244,
				name = "Music Box",
				description = "Tames almost any mount with 100% success rate.",
				price = 5000,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 36723,
				name = "Kooldown-Aid",
				description = "Resets spell cooldowns when consumed.",
				price = 300,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 36724,
				name = "Strike Enhancement",
				description = "Temporarily enhances critical strike power.",
				price = 300,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 36725,
				name = "Stamina Extension",
				description = "Restores 1 hour of stamina.",
				price = 200,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 36726,
				name = "Charm Upgrade",
				description = "Boosts charm activation chance for 1 hour.",
				price = 200,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 36727,
				name = "Wealth Duplex",
				description = "Doubles monster loot rate for 1 hour.",
				price = 500,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 36728,
				name = "Bestiary Betterment",
				description = "Doubles Bestiary kill progress for 1 hour.",
				price = 200,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 20272,
				name = "Bronze Epic Key",
				description = "Grants access into a MEDIUM dungeon or arena.",
				price = 100,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 20270,
				name = "Silver Epic Key",
				description = "Grants access into a HARD dungeon or arena.",
				price = 300,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 20273,
				name = "Golden Epic Key",
				description = "Grants access into a INFERNO dungeon or arena.",
				price = 800,
				deliverToBackpack = true,
			},
			{
				kind = 0,
				id = 20271,
				name = "Platinum Epic Key",
				description = "Grants access into a NIGHTMARE dungeon or arena.",
				price = 1500,
				deliverToBackpack = true,
			},

			-- Outfits (migrated from Walter Jaeger)
			{
				kind = 2,
				outfitId = { male = 1282, female = 1283 },
				addon = 0,
				name = "Falconer Outfit",
				description = "Unlocks the base Falconer outfit.",
				price = 10000,
			},
			{
				kind = 2,
				outfitId = { male = 1282, female = 1283 },
				addon = 1,
				name = "Falconer First Addon",
				description = "Unlocks the first addon for the Falconer outfit.",
				price = 8000,
			},
			{
				kind = 2,
				outfitId = { male = 1282, female = 1283 },
				addon = 2,
				name = "Falconer Second Addon",
				description = "Unlocks the second addon for the Falconer outfit.",
				price = 10000,
			},
			{
				kind = 2,
				outfitId = { male = 1206, female = 1207 },
				addon = 0,
				name = "Lion of War Outfit",
				description = "Unlocks the base Lion of War outfit.",
				price = 10000,
			},
			{
				kind = 2,
				outfitId = { male = 1206, female = 1207 },
				addon = 1,
				name = "Lion of War First Addon",
				description = "Unlocks the first addon for the Lion of War outfit.",
				price = 8000,
			},
			{
				kind = 2,
				outfitId = { male = 1206, female = 1207 },
				addon = 2,
				name = "Lion of War Second Addon",
				description = "Unlocks the second addon for the Lion of War outfit.",
				price = 10000,
			},

			-- Mounts (migrated from Walter Jaeger)
			{
				kind = 1,
				id = 1281,
				mountId = 163,
				name = "Antelope",
				description = "Unlocks the swift Antelope mount.",
				price = 10000,
			},
			{
				kind = 1,
				id = 1417,
				mountId = 182,
				name = "Phant",
				description = "Unlocks the Phant mount.",
				price = 8000,
			},

			-- Trophies & Furniture (delivered as decoration kits)
			{
				kind = 0,
				id = 32751,
				name = "Gozzler Trophy",
				description = "House decoration kit: Gozzler Trophy.",
				price = 500,
				wrapAsKit = true,
			},
			{
				kind = 0,
				id = 32754,
				name = "Bronze Hunter Trophy",
				description = "House decoration kit: Bronze Hunter Trophy.",
				price = 1000,
				wrapAsKit = true,
			},
			{
				kind = 0,
				id = 32752,
				name = "Sea Serpent Trophy",
				description = "House decoration kit: Sea Serpent Trophy.",
				price = 2000,
				wrapAsKit = true,
			},
			{
				kind = 0,
				id = 36749,
				name = "Many Faces Trophy",
				description = "House decoration kit: Many Faces Trophy.",
				price = 5000,
				wrapAsKit = true,
			},
			{
				kind = 0,
				id = 32753,
				name = "Hellflayer Trophy",
				description = "House decoration kit: Hellflayer Trophy.",
				price = 5000,
				wrapAsKit = true,
			},
			{
				kind = 0,
				id = 36750,
				name = "Falcon Pet",
				description = "House decoration kit: Falcon Pet.",
				price = 5000,
				wrapAsKit = true,
			},
			{
				kind = 0,
				id = 36748,
				name = "Brachiodemon Trophy",
				description = "House decoration kit: Brachiodemon Trophy.",
				price = 8000,
				wrapAsKit = true,
			},
			{
				kind = 0,
				id = 32755,
				name = "Silver Hunter Trophy",
				description = "House decoration kit: Silver Hunter Trophy.",
				price = 10000,
				wrapAsKit = true,
			},
			{
				kind = 0,
				id = 32756,
				name = "Gold Hunter Trophy",
				description = "House decoration kit: Gold Hunter Trophy.",
				price = 25000,
				wrapAsKit = true,
			},
		},
		soulpit = {
			authorizationSeconds = 10,
			-- Configure race ids when the server exposes a SoulPit engine adapter.
			raceIds = {},
		},
	}

	api.config.bounty.difficulties = {
		[api.difficulty.beginner] = {
			minimumLevel = 1,
			minimumStars = 2,
			maximumStars = 2,
			minimumKills = 50,
			maximumKills = 100,
			points = 3,
			experienceFactor = 15,
			weeklyKillMinimum = 10,
			weeklyKillMaximum = 30,
			weeklyItemMinimum = 5,
			weeklyItemMaximum = 15,
			weeklyKillCap = 200000,
		},
		[api.difficulty.adept] = {
			minimumLevel = 30,
			minimumStars = 2,
			maximumStars = 3,
			minimumKills = 100,
			maximumKills = 200,
			points = 7,
			experienceFactor = 97.5,
			weeklyKillMinimum = 30,
			weeklyKillMaximum = 60,
			weeklyItemMinimum = 15,
			weeklyItemMaximum = 30,
			weeklyKillCap = 800000,
		},
		[api.difficulty.expert] = {
			minimumLevel = 150,
			minimumStars = 3,
			maximumStars = 4,
			minimumKills = 200,
			maximumKills = 400,
			points = 16,
			experienceFactor = 510,
			weeklyKillMinimum = 50,
			weeklyKillMaximum = 80,
			weeklyItemMinimum = 30,
			weeklyItemMaximum = 50,
			weeklyKillCap = 3000000,
		},
		[api.difficulty.master] = {
			minimumLevel = 400,
			minimumStars = 4,
			maximumStars = 5,
			minimumKills = 300,
			maximumKills = 600,
			points = 27,
			experienceFactor = 1875,
			weeklyKillMinimum = 80,
			weeklyKillMaximum = 200,
			weeklyItemMinimum = 50,
			weeklyItemMaximum = 100,
			weeklyKillCap = 0,
		},
	}

	function api.isEnabled()
		return api.config.enabled == true
	end

	function api.isTaskboardEligible(player)
		if not player then
			return false
		end
		if type(player.getGroup) == "function" then
			local groupRead, group = pcall(player.getGroup, player)
			if groupRead and group and type(group.getAccess) == "function" then
				local accessRead, hasAccess = pcall(group.getAccess, group)
				if accessRead and hasAccess == true then
					return true
				end
			end
		end
		if type(player.getVocation) ~= "function" then
			return true
		end

		local vocationRead, vocation = pcall(player.getVocation, player)
		if not vocationRead or not vocation or type(vocation.getId) ~= "function" then
			return true
		end

		local idRead, vocationId = pcall(vocation.getId, vocation)
		if not idRead then
			return true
		end
		return tonumber(vocationId) ~= tonumber(rawget(_G, "VOCATION_NONE") or 0)
	end

	function api.getDifficultyForLevel(level)
		level = api.toFiniteNumber(level, 1)
		local selected = api.difficulty.beginner
		for difficulty, settings in pairs(api.config.bounty.difficulties) do
			if level >= settings.minimumLevel and difficulty > selected then
				selected = difficulty
			end
		end
		return selected
	end

	function api.normalizeDifficulty(value, fallback)
		value = api.toFiniteNumber(value)
		if value == nil or api.config.bounty.difficulties[value] == nil then
			return fallback or api.difficulty.beginner
		end
		return clamp(value, api.difficulty.beginner, api.difficulty.master)
	end

	function api.getUpgradeCost(level)
		level = clamp(level, 0, api.config.upgrades.maxLevel)
		return api.clampU16(api.config.upgrades.baseCost + (level * api.config.upgrades.costPerLevel))
	end

	function api.getWheelPrice(multiplier)
		multiplier = math.min(api.normalizeWheelMultiplier(multiplier), api.config.wheel.maximumMultiplier)
		return api.clampU32((50 * multiplier * multiplier) - (50 * multiplier) + 100)
	end

	function api.normalizeWheelMultiplier(value)
		-- The persisted value identifies the next offer. One terminal value beyond
		-- the last offer records that all available Promotion Points were bought.
		return clamp(api.toFiniteNumber(value, 1), 1, api.config.wheel.maximumMultiplier + 1)
	end

	function api.getShopOfferCount()
		local offers = api.config.shopOffers
		if type(offers) ~= "table" then
			return 0
		end
		-- One byte carries the total count and the Wheel offer is always last.
		return math.min(#offers, 0xFE)
	end

	function api.getShopOfferPrice(offer)
		if type(offer) ~= "table" then
			return nil
		end
		local price = tonumber(offer.price)
		if not price or price ~= price or price % 1 ~= 0 or price < 0 or price > 0xFFFFFFFF then
			return nil
		end
		return price
	end

	local function outfitLookType(value)
		value = tonumber(value)
		if not value or value % 1 ~= 0 or value <= 0 or value > 0xFFFF then
			return nil
		end
		return value
	end

	function api.getOutfitOfferData(offer)
		if type(offer) ~= "table" then
			return nil
		end
		local addon = tonumber(offer.addon) or 0
		if addon ~= addon or addon % 1 ~= 0 or addon < 0 or addon > 2 then
			return nil
		end

		local value = offer.lookType or offer.outfitId
		local male
		local female
		if type(value) == "table" then
			male = outfitLookType(value.male)
			female = outfitLookType(value.female)
		else
			male = outfitLookType(value)
			female = male
		end
		if not male or not female then
			return nil
		end

		return {
			male = male,
			female = female,
			addon = addon,
			key = tostring(male) .. "-" .. tostring(female),
		}
	end

	function api.getOutfitLookType(player, offer)
		local outfit = api.getOutfitOfferData(offer)
		if not outfit then
			return nil
		end
		local femaleSex = rawget(_G, "PLAYERSEX_FEMALE")
		if femaleSex ~= nil and player and type(player.getSex) == "function" and player:getSex() == femaleSex then
			return outfit.female
		end
		return outfit.male
	end

	function api.getWeeklyResetTimestamp(now)
		now = math.floor(api.toFiniteNumber(now, os.time()))
		local date = os.date("*t", now)
		local daysUntilMonday = (2 - date.wday) % 7

		local hour, minute = 0, 0
		local runtimeConfig = rawget(_G, "configManager")
		local runtimeKeys = rawget(_G, "configKeys")
		if type(runtimeConfig) == "table" and type(runtimeConfig.getString) == "function" and type(runtimeKeys) == "table" and runtimeKeys.GLOBAL_SERVER_SAVE_TIME ~= nil then
			local ok, configuredTime = pcall(runtimeConfig.getString, runtimeKeys.GLOBAL_SERVER_SAVE_TIME)
			local configuredHour, configuredMinute
			if ok then
				configuredHour, configuredMinute = tostring(configuredTime):match("^(%d%d?):(%d%d?):%d%d$")
			end
			if configuredHour then
				configuredHour = tonumber(configuredHour)
				configuredMinute = tonumber(configuredMinute)
				if configuredHour and configuredHour >= 0 and configuredHour <= 23 and configuredMinute and configuredMinute >= 0 and configuredMinute <= 59 then
					hour, minute = configuredHour, configuredMinute
				end
			end
		end
		local reset = os.time({
			year = date.year,
			month = date.month,
			day = date.day + daysUntilMonday,
			hour = hour,
			min = minute,
			sec = 0,
		})
		if reset <= now then
			reset = os.time({
				year = date.year,
				month = date.month,
				day = date.day + daysUntilMonday + 7,
				hour = hour,
				min = minute,
				sec = 0,
			})
		end
		return math.max(now + 1, reset)
	end

	function api.usesWeeklySoulsealsTail(player)
		local client = player and player:getClient()
		local versionString = client and client.versionString
		local known1520Build = "15.20.f23bc3"
		if type(versionString) == "string" then
			local normalizedVersion = versionString:lower()
			if normalizedVersion:sub(1, #known1520Build) == known1520Build then
				return true
			end

			local major, minor = normalizedVersion:match("^(%d+)%.(%d+)")
			major = tonumber(major)
			minor = tonumber(minor)
			if major and minor then
				return major > 15 or (major == 15 and minor >= 21)
			end
		end

		local numericVersion = math.floor(api.toFiniteNumber(client and client.version, 0))
		return numericVersion >= 1521
	end

	function api.supportsOfficialTaskboard(player)
		local client = player and player:getClient()
		local numericVersion = tonumber(client and client.version) or 0
		if numericVersion >= 1520 then
			return true
		end
		local versionString = client and client.versionString
		return type(versionString) == "string" and versionString:match("^15%.20%.") ~= nil
	end
end
