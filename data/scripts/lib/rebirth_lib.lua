-- TacoServer Rebirth System (Shared across Classic & Rebirth worlds)
RebirthSystem = RebirthSystem or {}

RebirthSystem.STORAGE_COUNT = 65600
RebirthSystem.SUBID_STATS = 14050

RebirthSystem.Config = {
	requiredLevel = 1000,
	resetLevel = 8,
	resetExperience = 4200,
	baseHealth = 185,
	baseMana = 90,
	baseCap = 470,
	-- Bonuses per Rebirth (infinite scaling)
	damagePercentPerRebirth = 1,          -- +1% outgoing damage per Rebirth
	healingPercentPerRebirth = 1,         -- +1% healing per Rebirth
	healthPercentPerRebirth = 1,          -- +1% Max HP per Rebirth
	manaPercentPerRebirth = 1,            -- +1% Max Mana per Rebirth
	damageReductionPerRebirth = 1,        -- +1% damage reduction per Rebirth
	maxDamageReductionPercent = 50,       -- Cap protection at 50%
	wheelPointsPerRebirth = 15,           -- +15 Wheel of Destiny extra points per Rebirth (active at level >= 51)
}

RebirthSystem.EquipmentSlots = {
	CONST_SLOT_HEAD,
	CONST_SLOT_NECKLACE,
	CONST_SLOT_ARMOR,
	CONST_SLOT_RIGHT,
	CONST_SLOT_LEFT,
	CONST_SLOT_LEGS,
	CONST_SLOT_FEET,
	CONST_SLOT_RING,
	CONST_SLOT_AMMO,
}

function Player.getRebirths(self)
	local val = tonumber(self:getStorageValue(RebirthSystem.STORAGE_COUNT)) or -1
	if val < 0 then
		if type(self.kv) == "function" then
			local kvVal = tonumber(self:kv():scoped("rebirth"):get("count")) or 0
			if kvVal > 0 then
				self:setStorageValue(RebirthSystem.STORAGE_COUNT, kvVal)
				return kvVal
			end
		end
		return 0
	end
	return val
end

function Player.setRebirths(self, count)
	count = math.max(0, math.floor(tonumber(count) or 0))
	self:setStorageValue(RebirthSystem.STORAGE_COUNT, count)
	if type(self.kv) == "function" then
		local rkv = self:kv():scoped("rebirth")
		rkv:set("count", count)
		rkv:set("wheel_bonus", count * RebirthSystem.Config.wheelPointsPerRebirth)
	end
	db.query(string.format("UPDATE `players` SET `rebirths` = %d WHERE `id` = %d;", count, self:getGuid()))
	return count
end

function Player.syncRebirthBonuses(self)
	local rb = self:getRebirths()
	if type(self.kv) == "function" then
		local rkv = self:kv():scoped("rebirth")
		rkv:set("count", rb)
		rkv:set("wheel_bonus", rb * RebirthSystem.Config.wheelPointsPerRebirth)
	end

	self:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT, RebirthSystem.SUBID_STATS)
	if rb > 0 then
		local hpPct = 100 + (rb * RebirthSystem.Config.healthPercentPerRebirth)
		local mpPct = 100 + (rb * RebirthSystem.Config.manaPercentPerRebirth)
		local cond = Condition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT)
		cond:setParameter(CONDITION_PARAM_SUBID, RebirthSystem.SUBID_STATS)
		cond:setParameter(CONDITION_PARAM_TICKS, -1)
		cond:setParameter(CONDITION_PARAM_STAT_MAXHITPOINTSPERCENT, hpPct)
		cond:setParameter(CONDITION_PARAM_STAT_MAXMANAPOINTSPERCENT, mpPct)
		self:addCondition(cond)
	end
	return rb
end

function RebirthSystem.getBonusSummary(rb)
	local dmg = rb * RebirthSystem.Config.damagePercentPerRebirth
	local heal = rb * RebirthSystem.Config.healingPercentPerRebirth
	local hp = rb * RebirthSystem.Config.healthPercentPerRebirth
	local mp = rb * RebirthSystem.Config.manaPercentPerRebirth
	local prot = math.min(rb * RebirthSystem.Config.damageReductionPerRebirth, RebirthSystem.Config.maxDamageReductionPercent)
	local wheel = rb * RebirthSystem.Config.wheelPointsPerRebirth
	return string.format(
		"+%d%% Damage | +%d%% Healing | +%d%% Max HP & Mana | +%d%% Protection | +%d Wheel Points (lvl 51+)",
		dmg, heal, hp, prot, wheel
	)
end

local function applyPostLogoutRebirthReset(playerGuid, playerName, newRebirths)
	-- Only update the database if the player is currently offline so we never race with an active session
	if Player(playerName) then
		return
	end
	local cfg = RebirthSystem.Config
	db.query(string.format(
		"UPDATE `players` SET `level` = %d, `experience` = %d, `health` = %d, `healthmax` = %d, `mana` = %d, `manamax` = %d, `cap` = %d, `rebirths` = %d WHERE `id` = %d;",
		cfg.resetLevel, cfg.resetExperience, cfg.baseHealth, cfg.baseHealth, cfg.baseMana, cfg.baseMana, cfg.baseCap, newRebirths, playerGuid
	))
end

function Player.performRebirth(self)
	local cfg = RebirthSystem.Config

	local tile = self:getTile()
	if not tile or not tile:hasFlag(TILESTATE_PROTECTIONZONE) then
		return false, "You must be inside a protection zone to perform a Rebirth."
	end

	if self:isPzLocked() or self:hasCondition(CONDITION_INFIGHT) then
		return false, "You cannot perform a Rebirth while in combat or with a PZ lock."
	end

	if self:getLevel() < cfg.requiredLevel then
		return false, string.format("You need at least level %d to perform a Rebirth. (Current level: %d)", cfg.requiredLevel, self:getLevel())
	end

	local inbox = self:getInbox()
	if not inbox then
		return false, "Could not access your depot Inbox. Please contact an administrator."
	end

	-- Move all worn equipment slots safely into the Depot Inbox
	local movedItems = 0
	for _, slot in ipairs(RebirthSystem.EquipmentSlots) do
		local eqItem = self:getSlotItem(slot)
		if eqItem then
			local moved = eqItem:moveTo(inbox, INDEX_WHEREEVER, FLAG_NOLIMIT)
			if not moved then
				return false, "Failed to move one of your equipped items to your Depot Inbox. Rebirth aborted safely."
			end
			movedItems = movedItems + 1
		end
	end

	local playerGuid = self:getGuid()
	local playerName = self:getName()
	local newRebirths = self:getRebirths() + 1

	-- Remove stat-boost condition before save so clean stats persist
	self:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_DEFAULT, RebirthSystem.SUBID_STATS)

	-- Persist new Rebirth count in storage, KV, and DB
	self:setRebirths(newRebirths)

	-- Broadcast celebration
	Game.broadcastMessage(
		string.format(
			"[Rebirth] %s has been reborn! (Rebirth #%d | %s)",
			playerName,
			newRebirths,
			RebirthSystem.getBonusSummary(newRebirths)
		),
		MESSAGE_EVENT_ADVANCE
	)

	-- Save player state (inbox items, storage, KV, skills, ML) and disconnect cleanly
	self:save()
	self:remove()

	-- Apply Level 8 reset immediately after synchronous logout save, plus a 200ms safety check
	applyPostLogoutRebirthReset(playerGuid, playerName, newRebirths)
	addEvent(applyPostLogoutRebirthReset, 200, playerGuid, playerName, newRebirths)
	return true
end
