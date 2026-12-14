local rewardCategories = {
	-- 35%: Resilience & Amplification potions
	{
		weight = 35,
		items = {
			{ id = 36729, name = "fire resilience" },
			{ id = 36730, name = "ice resilience" },
			{ id = 36731, name = "earth resilience" },
			{ id = 36732, name = "energy resilience" },
			{ id = 36733, name = "holy resilience" },
			{ id = 36734, name = "death resilience" },
			{ id = 36735, name = "physical resilience" },
			{ id = 36736, name = "fire amplification" },
			{ id = 36737, name = "ice amplification" },
			{ id = 36738, name = "earth amplification" },
			{ id = 36739, name = "energy amplification" },
			{ id = 36740, name = "holy amplification" },
			{ id = 36741, name = "death amplification" },
			{ id = 36742, name = "physical amplification" },
		},
	},
	-- 27%: BossWar figurines
	{
		weight = 27,
		items = {
			{ id = 23489, name = "brightlight figurine" },
			{ id = 23490, name = "gemlight figurine" },
			{ id = 23491, name = "manalight figurine" },
			{ id = 23492, name = "blacklight figurine" },
			{ id = 23493, name = "bloodlight figurine" },
		},
	},
	-- 8%: Special BossWar items
	{
		weight = 8,
		items = {
			{ id = 673, name = "opticorder hammer" },
			{ id = 11372, name = "interdimensional potion" },
			{ id = 11588, name = "glory elixir" },
		},
	},
	-- 20%: Powerful Imbuement Scrolls (all 24)
	{
		weight = 20,
		items = {
			{ id = 51444, name = "powerful bash scroll" },
			{ id = 51445, name = "powerful blockade scroll" },
			{ id = 51446, name = "powerful chop scroll" },
			{ id = 51447, name = "powerful cloud fabric scroll" },
			{ id = 51448, name = "powerful demon presence scroll" },
			{ id = 51449, name = "powerful dragon hide scroll" },
			{ id = 51450, name = "powerful electrify scroll" },
			{ id = 51451, name = "powerful epiphany scroll" },
			{ id = 51452, name = "powerful featherweight scroll" },
			{ id = 51453, name = "powerful frost scroll" },
			{ id = 51454, name = "powerful lich shroud scroll" },
			{ id = 51455, name = "powerful precision scroll" },
			{ id = 51456, name = "powerful punch scroll" },
			{ id = 51457, name = "powerful quara scale scroll" },
			{ id = 51458, name = "powerful reap scroll" },
			{ id = 51459, name = "powerful scorch scroll" },
			{ id = 51460, name = "powerful slash scroll" },
			{ id = 51461, name = "powerful snake skin scroll" },
			{ id = 51462, name = "powerful strike scroll" },
			{ id = 51463, name = "powerful swiftness scroll" },
			{ id = 51464, name = "powerful vampirism scroll" },
			{ id = 51465, name = "powerful venom scroll" },
			{ id = 51466, name = "powerful vibrancy scroll" },
			{ id = 51467, name = "powerful void scroll" },
		},
	},
	-- 10%: Wheel of Destiny Promotion Scrolls (weighted by tier)
	{
		weight = 10,
		items = {
			{ id = 43946, name = "abridged promotion scroll", weight = 35 },
			{ id = 43947, name = "basic promotion scroll", weight = 28 },
			{ id = 43948, name = "revised promotion scroll", weight = 19 },
			{ id = 43949, name = "extended promotion scroll", weight = 12 },
			{ id = 43950, name = "advanced promotion scroll", weight = 6 },
		},
	},
}

local function pickWeighted(entries)
	local totalWeight = 0
	for _, entry in ipairs(entries) do
		totalWeight = totalWeight + (entry.weight or 1)
	end

	local roll = math.random(1, totalWeight)
	local cumulative = 0
	for _, entry in ipairs(entries) do
		cumulative = cumulative + (entry.weight or 1)
		if roll <= cumulative then
			return entry
		end
	end
	return entries[#entries]
end

local surpriseCube = Action()

function surpriseCube.onUse(player, item, fromPosition, target, toPosition, isHotkey)
	if not player then
		return false
	end

	local category = pickWeighted(rewardCategories)
	local rewardItem = pickWeighted(category.items)
	local coinamount = math.random(1, 100)

	player:addItem(rewardItem.id, 1)
	player:addItem(3043, coinamount)
	item:remove(1)

	player:sendTextMessage(MESSAGE_EVENT_ADVANCE, "You received " .. rewardItem.name .. " and " .. coinamount .. " crystal coins.")
	return true
end

surpriseCube:id(23488)
surpriseCube:register()
