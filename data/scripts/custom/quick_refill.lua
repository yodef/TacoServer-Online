-- TacoServer Quick Supplies (!supplies / !supplies now / !restock) - Protection Zone Only
-- Lets players configure a persistent supply preset (Potions, Runes, Ammo) and
-- refill only the missing amounts directly from their bank at exact NPC prices.

QuickRefill = QuickRefill or {}

QuickRefill.Categories = {
	{
		key = "potions",
		name = "Potions",
		items = {
			{ id = 268, name = "Mana Potion", price = 56 },
			{ id = 237, name = "Strong Mana Potion", price = 108 },
			{ id = 238, name = "Great Mana Potion", price = 158 },
			{ id = 23373, name = "Ultimate Mana Potion", price = 488 },
			{ id = 266, name = "Health Potion", price = 50 },
			{ id = 236, name = "Strong Health Potion", price = 115 },
			{ id = 239, name = "Great Health Potion", price = 225 },
			{ id = 7643, name = "Ultimate Health Potion", price = 379 },
			{ id = 23375, name = "Supreme Health Potion", price = 650 },
			{ id = 7642, name = "Great Spirit Potion", price = 254 },
			{ id = 23374, name = "Ultimate Spirit Potion", price = 488 },
		},
	},
	{
		key = "runes",
		name = "Runes",
		items = {
			{ id = 3155, name = "Sudden Death Rune", price = 162 },
			{ id = 3191, name = "Great Fireball Rune", price = 64 },
			{ id = 3161, name = "Avalanche Rune", price = 64 },
			{ id = 3202, name = "Thunderstorm Rune", price = 52 },
			{ id = 3175, name = "Stone Shower Rune", price = 41 },
			{ id = 3180, name = "Magic Wall Rune", price = 116 },
			{ id = 3156, name = "Wild Growth Rune", price = 160 },
			{ id = 3149, name = "Energy Bomb Rune", price = 203 },
			{ id = 3166, name = "Energy Wall Rune", price = 85 },
			{ id = 3192, name = "Fire Bomb Rune", price = 147 },
			{ id = 3190, name = "Fire Wall Rune", price = 61 },
			{ id = 3173, name = "Poison Bomb Rune", price = 85 },
			{ id = 3160, name = "Ultimate Healing Rune", price = 175 },
		},
	},
	{
		key = "ammo",
		name = "Ammunition",
		items = {
			{ id = 25757, name = "Diamond Arrow", price = 130 },
			{ id = 25758, name = "Spectral Bolt", price = 70 },
			{ id = 15793, name = "Crystalline Arrow", price = 20 },
			{ id = 16141, name = "Prismatic Bolt", price = 20 },
			{ id = 7368, name = "Assassin Star", price = 100 },
		},
	},
}

QuickRefill.Amounts = { 0, 50, 100, 200, 300, 500, 800, 1000, 1500, 2000 }

QuickRefill.ItemById = {}
for _, cat in ipairs(QuickRefill.Categories) do
	for _, it in ipairs(cat.items) do
		QuickRefill.ItemById[it.id] = it
	end
end

local function isInPz(player)
	local tile = player:getTile()
	return tile ~= nil and tile:hasFlag(TILESTATE_PROTECTIONZONE)
end

function QuickRefill.getPresetAmount(player, itemId)
	local val = tonumber(player:kv():scoped("quick-refill"):get(tostring(itemId))) or 0
	return math.max(0, math.floor(val))
end

function QuickRefill.setPresetAmount(player, itemId, amount)
	amount = math.max(0, math.floor(tonumber(amount) or 0))
	player:kv():scoped("quick-refill"):set(tostring(itemId), amount)
end

local function getConfiguredPreset(player)
	local list = {}
	for _, cat in ipairs(QuickRefill.Categories) do
		for _, it in ipairs(cat.items) do
			local targetAmt = QuickRefill.getPresetAmount(player, it.id)
			if targetAmt > 0 then
				table.insert(list, { item = it, target = targetAmt })
			end
		end
	end
	return list
end

function QuickRefill.clearPreset(player)
	local kv = player:kv():scoped("quick-refill")
	for _, cat in ipairs(QuickRefill.Categories) do
		for _, it in ipairs(cat.items) do
			kv:set(tostring(it.id), 0)
		end
	end
end

function QuickRefill.executeRefill(player)
	if not isInPz(player) then
		local msg = "You can only refill supplies inside a Protection Zone."
		player:sendTextMessage(MESSAGE_STATUS, msg)
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return false, msg
	end

	local preset = getConfiguredPreset(player)
	if #preset == 0 then
		local msg = "Your supply preset is empty! Set target quantities first."
		player:sendTextMessage(MESSAGE_STATUS, "[Quick Supplies] " .. msg)
		return false, msg
	end

	local totalSpent = 0
	local boughtParts = {}
	local skippedNotes = {}

	for _, entry in ipairs(preset) do
		local it = entry.item
		local currentCount = player:getItemCount(it.id)
		local needed = entry.target - currentCount

		if needed > 0 then
			local iType = ItemType(it.id)
			local unitWeight = iType and iType:getWeight(1) or 0
			local maxAffordable = math.floor((player:getMoney() + player:getBankBalance()) / it.price)
			local maxByCap = (unitWeight > 0) and math.floor(player:getFreeCapacity() / unitWeight) or needed
			local toBuy = math.min(needed, maxAffordable, maxByCap)

			if toBuy <= 0 then
				if maxAffordable <= 0 then
					table.insert(skippedNotes, it.name .. " (not enough gold)")
				else
					table.insert(skippedNotes, it.name .. " (not enough cap)")
				end
			else
				local delivered = 0
				local remaining = toBuy
				local bpFull = false

				while remaining > 0 do
					local chunk = math.min(100, remaining)
					local chunkCost = chunk * it.price
					if not player:removeMoneyBank(chunkCost) then
						break
					end
					local addedItem = player:addItem(it.id, chunk, false)
					if addedItem then
						delivered = delivered + chunk
						totalSpent = totalSpent + chunkCost
						remaining = remaining - chunk
					else
						-- Refund chunk cost safely if backpack has no free slot
						player:setBankBalance(player:getBankBalance() + chunkCost)
						bpFull = true
						break
					end
				end

				if delivered > 0 then
					table.insert(boughtParts, string.format("%dx %s", delivered, it.name))
				end
				if bpFull then
					table.insert(skippedNotes, it.name .. " (backpack full)")
				elseif toBuy < needed then
					if maxByCap < needed then
						table.insert(skippedNotes, it.name .. " (partial: low cap)")
					elseif maxAffordable < needed then
						table.insert(skippedNotes, it.name .. " (partial: low gold)")
					end
				end
			end
		end
	end

	if #boughtParts == 0 then
		if #skippedNotes > 0 then
			local msg = "Could not refill: " .. table.concat(skippedNotes, ", ") .. "."
			player:sendTextMessage(MESSAGE_STATUS, "[Quick Supplies] " .. msg)
			return false, msg
		else
			local msg = "Your supplies are already full according to your preset!"
			player:sendTextMessage(MESSAGE_LOOK, "[Quick Supplies] " .. msg)
			return true, msg
		end
	end

	player:getPosition():sendMagicEffect(CONST_ME_MAGIC_BLUE)
	local summary = string.format(
		"Purchased %s for %d gp.",
		table.concat(boughtParts, ", "),
		totalSpent
	)
	if #skippedNotes > 0 then
		summary = summary .. " (" .. table.concat(skippedNotes, "; ") .. ")"
	end
	player:sendTextMessage(MESSAGE_LOOK, "[Quick Supplies] " .. summary)
	return true, summary
end

-- Forward declarations for modal navigation
local openMainWindow
local openCategoryMenu
local openCategoryItems
local openAmountPicker

openAmountPicker = function(player, catIndex, item)
	local currentAmt = QuickRefill.getPresetAmount(player, item.id)
	local window = ModalWindow({
		title = "Refill Amount - " .. item.name,
		message = string.format(
			"Item: %s (%d gp each)\nCurrent preset amount: %d\n\nChoose the target amount to keep in your backpack:",
			item.name, item.price, currentAmt
		),
	})

	for _, amt in ipairs(QuickRefill.Amounts) do
		local label = (amt == 0) and "0 (Remove from preset)" or string.format("%d (%d gp max)", amt, amt * item.price)
		window:addChoice(label, function(p, btn)
			if btn.name == "Save" then
				QuickRefill.setPresetAmount(p, item.id, amt)
				p:sendTextMessage(MESSAGE_LOOK, string.format("[Quick Supplies] Set %s target to %d.", item.name, amt))
				openCategoryItems(p, catIndex)
			end
			return true
		end)
	end

	window:addButton("Save")
	window:addButton("Back", function(p) openCategoryItems(p, catIndex) end)
	window:addButton("Close")
	window:setDefaultEnterButton(0)
	window:setDefaultEscapeButton(2)
	window:sendToPlayer(player)
end

openCategoryItems = function(player, catIndex)
	local cat = QuickRefill.Categories[catIndex]
	if not cat then
		openCategoryMenu(player)
		return
	end

	local window = ModalWindow({
		title = "Quick Supplies - " .. cat.name,
		message = "Select an item to set its target quantity in your preset:",
	})

	for _, it in ipairs(cat.items) do
		local amt = QuickRefill.getPresetAmount(player, it.id)
		local tag = amt > 0 and string.format(" [Preset: %d]", amt) or ""
		local label = string.format("%s (%d gp)%s", it.name, it.price, tag)
		window:addChoice(label, function(p, btn)
			if btn.name == "Select" then
				openAmountPicker(p, catIndex, it)
			end
			return true
		end)
	end

	window:addButton("Select")
	window:addButton("Back", function(p) openCategoryMenu(p) end)
	window:addButton("Close")
	window:setDefaultEnterButton(0)
	window:setDefaultEscapeButton(2)
	window:sendToPlayer(player)
end

openCategoryMenu = function(player)
	local window = ModalWindow({
		title = "Quick Supplies - Categories",
		message = "Choose a supply category to configure your preset:",
	})

	for idx, cat in ipairs(QuickRefill.Categories) do
		window:addChoice(cat.name, function(p, btn)
			if btn.name == "Select" then
				openCategoryItems(p, idx)
			end
			return true
		end)
	end

	window:addButton("Select")
	window:addButton("Back", function(p) openMainWindow(p) end)
	window:addButton("Close")
	window:setDefaultEnterButton(0)
	window:setDefaultEscapeButton(2)
	window:sendToPlayer(player)
end

openMainWindow = function(player)
	if not isInPz(player) then
		player:sendTextMessage(MESSAGE_STATUS, "You can only use !supplies inside a protection zone.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return
	end

	local preset = getConfiguredPreset(player)
	local lines = { "=== QUICK SUPPLIES (PZ ONLY) ===", "" }
	if #preset == 0 then
		table.insert(lines, "No supplies configured yet.")
		table.insert(lines, "Choose 'Configure Preset' to set your potions, runes, and ammo.")
	else
		table.insert(lines, "Current Preset (tip: type '!supplies now' for instant refill):")
		local estCost = 0
		for _, entry in ipairs(preset) do
			local cur = player:getItemCount(entry.item.id)
			local miss = math.max(0, entry.target - cur)
			estCost = estCost + (miss * entry.item.price)
			table.insert(lines, string.format("- %s: %d / %d (missing %d)", entry.item.name, cur, entry.target, miss))
		end
		table.insert(lines, string.format("\nEstimated refill cost: %d gp", estCost))
	end

	local window = ModalWindow({
		title = "Quick Supplies",
		message = table.concat(lines, "\n"),
	})

	window:addChoice("Refill Now (Buy Missing Supplies)", function(p, btn)
		if btn.name == "Select" then
			QuickRefill.executeRefill(p)
		end
		return true
	end)

	window:addChoice("Configure Preset (Potions / Runes / Ammo)", function(p, btn)
		if btn.name == "Select" then
			openCategoryMenu(p)
		end
		return true
	end)

	window:addChoice("Clear Preset", function(p, btn)
		if btn.name == "Select" then
			QuickRefill.clearPreset(p)
			p:sendTextMessage(MESSAGE_LOOK, "[Quick Supplies] Your supply preset has been cleared.")
			openMainWindow(p)
		end
		return true
	end)

	window:addButton("Select")
	window:addButton("Close")
	window:setDefaultEnterButton(0)
	window:setDefaultEscapeButton(1)
	window:sendToPlayer(player)
end

local refillTalk = TalkAction("!supplies", "/supplies", "!restock", "/restock")

function refillTalk.onSay(player, words, param)
	param = (param or ""):gsub("^%s*(.-)%s*$", "%1"):lower()
	if param == "now" or param == "buy" then
		QuickRefill.executeRefill(player)
		return true
	end

	if TacoHub and TacoHub.isOtcPlayer and TacoHub.isOtcPlayer(player) then
		TacoHub.sendTab(player, "supplies", true)
		return true
	end

	if not isInPz(player) then
		player:sendTextMessage(MESSAGE_STATUS, "You can only use !supplies inside a protection zone.")
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		return true
	end

	openMainWindow(player)
	return true
end

refillTalk:separator(" ")
refillTalk:groupType("normal")
refillTalk:register()
