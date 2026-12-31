-- Stance System Core Library (Tibia RL Authentic Vocation Stances)
StanceSystem = StanceSystem or {}

-- Sub IDs for attribute conditions
StanceSystem.SUBID_KNIGHT   = AttrSubId_BloodRageProtector or 9
StanceSystem.SUBID_PALADIN  = AttrSubId_Sharpshooter or 10
StanceSystem.SUBID_SORCERER = 1200
StanceSystem.SUBID_DRUID    = 1300
StanceSystem.SUBID_AURA_DEBUFF = 1250
StanceSystem.OPCODE_ACTIVE_STANCES = 225

function StanceSystem.getVirtueKey(player)
	if not player or not player.getVirtue then
		return ""
	end
	local v = player:getVirtue()
	if v == Virtue_Harmony then
		return "virtue-harmony"
	elseif v == Virtue_Justice then
		return "virtue-justice"
	elseif v == Virtue_Sustain then
		return "virtue-sustain"
	end
	return ""
end

function StanceSystem.sendActiveState(player)
	if not player then
		return
	end
	local stance = StanceSystem.getActiveStance(player) or ""
	local aura = StanceSystem.getActiveAura(player) or ""
	local virtue = StanceSystem.getVirtueKey(player) or ""
	local encoded = string.format('{"stance":"%s","aura":"%s","virtue":"%s"}', stance, aura, virtue)
	player:sendExtendedOpcode(StanceSystem.OPCODE_ACTIVE_STANCES, encoded)
end

-- Runtime tracking tables (in-memory, fast O(1))
StanceSystem.ConversionState = StanceSystem.ConversionState or {}
StanceSystem.ActiveInstantSpell = StanceSystem.ActiveInstantSpell or {}
StanceSystem.AuraThrottle = StanceSystem.AuraThrottle or {}

local function createCondition(subId, params)
	if not params or next(params) == nil then
		return nil
	end
	local cond = Condition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, subId)
	cond:setParameter(CONDITION_PARAM_SUBID, subId)
	cond:setParameter(CONDITION_PARAM_TICKS, -1)
	cond:setParameter(CONDITION_PARAM_BUFF_SPELL, true)
	for param, value in pairs(params) do
		cond:setParameter(param, value)
	end
	return cond
end

StanceSystem.Definitions = {
	-- KNIGHT STANCES
	["blood-rage"] = {
		name = "Blood Rage",
		vocation = "knight",
		subId = StanceSystem.SUBID_KNIGHT,
		params = {
			[CONDITION_PARAM_SKILL_MELEEPERCENT] = 125,
			[CONDITION_PARAM_BUFF_DAMAGERECEIVED] = 115,
		},
		desc = "+25% Melee Skill, +15% Damage Taken",
	},
	["protector"] = {
		name = "Protector",
		vocation = "knight",
		subId = StanceSystem.SUBID_KNIGHT,
		params = {
			[CONDITION_PARAM_SKILL_SHIELDPERCENT] = 130,
			[CONDITION_PARAM_BUFF_DAMAGEDEALT] = 85,
			[CONDITION_PARAM_BUFF_DAMAGERECEIVED] = 85,
		},
		desc = "+30% Shielding, -15% Damage Taken, -15% Damage Dealt",
	},

	-- PALADIN STANCES
	["sharpshooter"] = {
		name = "Sharpshooter",
		vocation = "paladin",
		subId = StanceSystem.SUBID_PALADIN,
		params = {
			[CONDITION_PARAM_SKILL_DISTANCEPERCENT] = 132,
		},
		desc = "+32% Distance Skill",
	},
	["sniper"] = {
		name = "Sharpshooter",
		vocation = "paladin",
		subId = StanceSystem.SUBID_PALADIN,
		params = {
			[CONDITION_PARAM_SKILL_DISTANCEPERCENT] = 132,
		},
		desc = "+32% Distance Skill",
	},
	["divine-defiance"] = {
		name = "Divine Defiance",
		vocation = "paladin",
		subId = StanceSystem.SUBID_PALADIN,
		params = {},
		desc = "+6% Distance Skill as Holy & Healing ML, 12% Ranged Dodge",
	},
	["radiant-evasion"] = {
		name = "Divine Defiance",
		vocation = "paladin",
		subId = StanceSystem.SUBID_PALADIN,
		params = {},
		desc = "+6% Distance Skill as Holy & Healing ML, 12% Ranged Dodge",
	},

	-- SORCERER ELEMENTAL STANCES
	["flames"] = {
		name = "Master of Flames",
		vocation = "sorcerer",
		subId = StanceSystem.SUBID_SORCERER,
		element = COMBAT_FIREDAMAGE,
		effect = CONST_ME_FIREATTACK,
		areaEffect = CONST_ME_FIREAREA,
		waveEffect = CONST_ME_HITBYFIRE,
		strikeEffect = CONST_ME_FIREATTACK,
		distanceEffect = CONST_ANI_FIRE,
		params = {},
		desc = "+4% Fire Spell Base Damage; Fire spells convert your next non-Fire spell to Fire",
	},
	["thunder"] = {
		name = "Master of Thunder",
		vocation = "sorcerer",
		subId = StanceSystem.SUBID_SORCERER,
		element = COMBAT_ENERGYDAMAGE,
		effect = CONST_ME_ENERGYHIT,
		areaEffect = CONST_ME_ENERGYAREA,
		waveEffect = CONST_ME_PURPLEENERGY,
		strikeEffect = CONST_ME_ENERGYHIT,
		distanceEffect = CONST_ANI_ENERGYBALL,
		params = {},
		desc = "+4% Energy Spell Crit Chance; Energy spells convert your next non-Energy spell to Energy",
	},
	["decay"] = {
		name = "Master of Decay",
		vocation = "sorcerer",
		subId = StanceSystem.SUBID_SORCERER,
		element = COMBAT_DEATHDAMAGE,
		effect = CONST_ME_MORTAREA,
		areaEffect = CONST_ME_MORTAREA,
		waveEffect = CONST_ME_MORTAREA,
		strikeEffect = CONST_ME_MORTAREA,
		distanceEffect = CONST_ANI_SUDDENDEATH,
		params = {},
		desc = "+30% Death Spell Crit Extra Damage; Death spells convert your next non-Death spell to Death",
	},

	-- DRUID STANCES
	["synthesis"] = {
		name = "Elemental Synthesis",
		vocation = "druid",
		subId = StanceSystem.SUBID_DRUID,
		params = {},
		desc = "+10% of Magic Level as bonus Ice & Earth Magic Level",
	},
	["conservation"] = {
		name = "Shared Conservation",
		vocation = "druid",
		subId = StanceSystem.SUBID_DRUID,
		params = {
			[CONDITION_PARAM_BUFF_HEALINGRECEIVED] = 110,
		},
		desc = "+10% Self-Healing, 30% bounce heal to lowest-HP ally on Heal Friend & Nature's Embrace",
	},
}

-- Sorcerer Crippling Aura Stances (can be active simultaneously with 1 Elemental Stance)
StanceSystem.AuraDefinitions = {
	["exposed-weakness"] = {
		name = "Aura of Exposed Weakness",
		vocation = "sorcerer",
		desc = "Spells, runes & attacks apply Expose Weakness (-10% enemy damage, -20% w/ Wheel)",
	},
	["sapped-strength"] = {
		name = "Aura of Sapped Strength",
		vocation = "sorcerer",
		desc = "Spells, runes & attacks apply Sap Strength (+8% damage taken / Elemental Pierce)",
	},
}

function StanceSystem.getActiveStance(player)
	if not player then
		return nil
	end
	local fromKv = player:kv():get("active-stance")
	if fromKv and StanceSystem.Definitions[fromKv] then
		return fromKv
	end
	return nil
end

function StanceSystem.getActiveAura(player)
	if not player then
		return nil
	end
	local fromKv = player:kv():get("active-aura-stance")
	if fromKv and StanceSystem.AuraDefinitions[fromKv] then
		return fromKv
	end
	return nil
end

function StanceSystem.removeCurrentStance(player)
	if not player then
		return
	end
	local current = StanceSystem.getActiveStance(player)
	if current then
		local curDef = StanceSystem.Definitions[current]
		if curDef then
			player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, curDef.subId)
		end
	end
	player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, StanceSystem.SUBID_KNIGHT)
	player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, StanceSystem.SUBID_PALADIN)
	player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, StanceSystem.SUBID_SORCERER)
	player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, StanceSystem.SUBID_DRUID)
	player:kv():remove("active-stance")
	StanceSystem.ConversionState[player:getId()] = nil
end

function StanceSystem.removeCurrentAura(player)
	if not player then
		return
	end
	player:kv():remove("active-aura-stance")
end

function StanceSystem.toggle(player, stanceKey, effect)
	if not player then
		return false
	end
	local def = StanceSystem.Definitions[stanceKey]
	if not def then
		return false
	end

	local current = StanceSystem.getActiveStance(player)
	if current == stanceKey or (current and StanceSystem.Definitions[current] and StanceSystem.Definitions[current].name == def.name) then
		StanceSystem.removeCurrentStance(player)
		player:sendTextMessage(MESSAGE_LOOK, string.format("You deactivated %s Stance and returned to Neutral.", def.name))
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		StanceSystem.sendActiveState(player)
		return true
	end

	StanceSystem.removeCurrentStance(player)

	local cond = createCondition(def.subId, def.params)
	if cond then
		player:addCondition(cond)
	end
	player:kv():set("active-stance", stanceKey)
	StanceSystem.ConversionState[player:getId()] = nil

	player:sendTextMessage(MESSAGE_LOOK, string.format("%s Stance activated (%s).", def.name, def.desc))
	if effect then
		player:getPosition():sendMagicEffect(effect)
	end
	StanceSystem.sendActiveState(player)
	return true
end

function StanceSystem.toggleAura(player, auraKey, effect)
	if not player then
		return false
	end
	local def = StanceSystem.AuraDefinitions[auraKey]
	if not def then
		return false
	end

	local current = StanceSystem.getActiveAura(player)
	if current == auraKey then
		StanceSystem.removeCurrentAura(player)
		player:sendTextMessage(MESSAGE_LOOK, string.format("You deactivated %s.", def.name))
		player:getPosition():sendMagicEffect(CONST_ME_POFF)
		StanceSystem.sendActiveState(player)
		return true
	end

	player:kv():set("active-aura-stance", auraKey)
	player:sendTextMessage(MESSAGE_LOOK, string.format("%s activated (%s).", def.name, def.desc))
	if effect then
		player:getPosition():sendMagicEffect(effect)
	end
	StanceSystem.sendActiveState(player)
	return true
end

function StanceSystem.onLogin(player)
	if not player then
		return
	end
	StanceSystem.ConversionState[player:getId()] = nil

	local current = StanceSystem.getActiveStance(player)
	if current then
		local def = StanceSystem.Definitions[current]
		if def then
			player:removeCondition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, def.subId)
			local cond = createCondition(def.subId, def.params)
			if cond then
				player:addCondition(cond)
			end
			player:sendTextMessage(MESSAGE_LOOK, string.format("Active Stance: %s (%s).", def.name, def.desc))
		end
	end

	local aura = StanceSystem.getActiveAura(player)
	if aura then
		local auraDef = StanceSystem.AuraDefinitions[aura]
		if auraDef then
			player:sendTextMessage(MESSAGE_LOOK, string.format("Active Aura: %s (%s).", auraDef.name, auraDef.desc))
		end
	end

	local pid = player:getId()
	addEvent(function()
		local p = Player(pid)
		if p then
			StanceSystem.sendActiveState(p)
		end
	end, 500)
end

-- Druid Shared Conservation: 30% bounce heal on Heal Friend / Nature's Embrace
function StanceSystem.triggerSharedConservationBounce(caster, primaryTarget, minHeal, maxHeal)
	if not caster or not caster:isPlayer() then
		return
	end
	if StanceSystem.getActiveStance(caster) ~= "conservation" then
		return
	end

	local casterPos = caster:getPosition()
	local candidates = {}

	-- Collect party members + caster
	local party = caster:getParty()
	if party then
		local leader = party:getLeader()
		if leader and leader:isPlayer() then
			table.insert(candidates, leader)
		end
		for _, member in ipairs(party:getMembers()) do
			if member and member:isPlayer() then
				table.insert(candidates, member)
			end
		end
	else
		table.insert(candidates, caster)
	end

	local bestTarget = nil
	local lowestRatio = 1.0
	local primaryId = primaryTarget and primaryTarget:getId() or 0

	for _, ally in ipairs(candidates) do
		if ally:getId() ~= primaryId and ally:getHealth() > 0 then
			local maxHp = ally:getMaxHealth()
			if maxHp > 0 and ally:getHealth() < maxHp then
				local pos = ally:getPosition()
				if pos.z == casterPos.z and math.abs(pos.x - casterPos.x) <= 7 and math.abs(pos.y - casterPos.y) <= 5 then
					local ratio = ally:getHealth() / maxHp
					if ratio < lowestRatio then
						lowestRatio = ratio
						bestTarget = ally
					end
				end
			end
		end
	end

	if not bestTarget then
		return
	end

	local baseRoll = math.random(math.floor(minHeal), math.max(math.floor(minHeal), math.floor(maxHeal)))
	local bounceHeal = math.max(1, math.floor(baseRoll * 0.30))

	-- Independent critical hit chance (base 10% if wearing crit imbuement / standard check)
	local critChance = 0
	if caster.getCriticalHitChance then
		critChance = caster:getCriticalHitChance() or 0
	end
	if critChance > 0 and math.random(100) <= critChance then
		bounceHeal = math.floor(bounceHeal * 1.5)
		bestTarget:getPosition():sendMagicEffect(CONST_ME_CRITICAL_DAMAGE)
	end

	bestTarget:addHealth(bounceHeal)
	bestTarget:getPosition():sendMagicEffect(CONST_ME_MAGIC_GREEN)
end

-- Sorcerer Elemental Stance Spell Execution Wrapper (instant spells ONLY, never runes)
-- Swaps COMBAT_PARAM_TYPE, COMBAT_PARAM_EFFECT (and optional DISTANCEEFFECT) dynamically
-- so the entire spell shape renders in the converted element's animation/color.
function StanceSystem.executeSorcererSpell(creature, combat, var, origType, origEffect, origDistanceEffect, style)
	local player = creature and creature:getPlayer() or nil
	if not player then
		return combat:execute(creature, var), false, nil
	end

	local stanceKey = StanceSystem.getActiveStance(player)
	if stanceKey ~= "flames" and stanceKey ~= "thunder" and stanceKey ~= "decay" then
		return combat:execute(creature, var), false, nil
	end

	local def = StanceSystem.Definitions[stanceKey]
	if not def then
		return combat:execute(creature, var), false, nil
	end

	local pid = player:getId()
	local state = StanceSystem.ConversionState[pid]
	if not state or state.stance ~= stanceKey then
		state = { stance = stanceKey, armed = false }
		StanceSystem.ConversionState[pid] = state
	end

	-- 1) Natural matching element spell: apply passive bonus in on_combat_stances & arm next non-matching spell
	if origType == def.element then
		StanceSystem.ActiveInstantSpell[pid] = { stance = stanceKey, converted = false, naturalElement = origType }
		local ok = combat:execute(creature, var)
		StanceSystem.ActiveInstantSpell[pid] = nil
		if ok then
			state.armed = true
		end
		return ok, false, nil
	end

	-- 2) Non-matching element spell while armed: convert element + full spell animation/color
	if state.armed then
		local convEffect = def.areaEffect or def.effect
		if style == "wave" then
			convEffect = def.waveEffect or convEffect
		elseif style == "strike" then
			convEffect = def.strikeEffect or convEffect
		end

		combat:setParameter(COMBAT_PARAM_TYPE, def.element)
		if convEffect then
			combat:setParameter(COMBAT_PARAM_EFFECT, convEffect)
		end
		if origDistanceEffect and def.distanceEffect then
			combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, def.distanceEffect)
		end

		StanceSystem.ActiveInstantSpell[pid] = { stance = stanceKey, converted = true, naturalElement = origType }
		local ok = combat:execute(creature, var)
		StanceSystem.ActiveInstantSpell[pid] = nil

		-- Always restore original combat parameters immediately
		combat:setParameter(COMBAT_PARAM_TYPE, origType)
		if origEffect then
			combat:setParameter(COMBAT_PARAM_EFFECT, origEffect)
		end
		if origDistanceEffect then
			combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, origDistanceEffect)
		end

		if ok then
			state.armed = false
			return true, true, stanceKey
		end
		return false, false, nil
	end

	-- 3) Non-matching spell without armed conversion: cast normally
	return combat:execute(creature, var), false, nil
end

-- Helper for delayed secondary hits (e.g. Death Echo's 1s echo) that inherit the initial cast's conversion
function StanceSystem.executeConvertedCombat(player, combat, var, origType, origEffect, convStanceKey)
	local def = convStanceKey and StanceSystem.Definitions[convStanceKey] or nil
	if not def then
		return combat:execute(player, var)
	end
	local convEffect = def.areaEffect or def.effect
	combat:setParameter(COMBAT_PARAM_TYPE, def.element)
	if convEffect then
		combat:setParameter(COMBAT_PARAM_EFFECT, convEffect)
	end
	local ok = combat:execute(player, var)
	combat:setParameter(COMBAT_PARAM_TYPE, origType)
	if origEffect then
		combat:setParameter(COMBAT_PARAM_EFFECT, origEffect)
	end
	return ok
end
