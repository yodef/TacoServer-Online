local function calcLightningDamage(player, level, maglevel)
	local min = (level / 5) + (maglevel * 2.2) + 12
	local max = (level / 5) + (maglevel * 3.4) + 21
	return -min, -max
end

local function calcLightningChain(creature)
	local bounces = 6
	return bounces + 1, 4, false
end

local combatEnergy = Combat()
combatEnergy:setParameter(COMBAT_PARAM_TYPE, COMBAT_ENERGYDAMAGE)
combatEnergy:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_ENERGYAREA)
combatEnergy:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_ENERGY)
function onGetFormulaValuesEnergy(player, level, maglevel)
	return calcLightningDamage(player, level, maglevel)
end
function getChainValueEnergy(creature)
	return calcLightningChain(creature)
end
combatEnergy:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesEnergy")
combatEnergy:setCallback(CALLBACK_PARAM_CHAINVALUE, "getChainValueEnergy")

local combatFire = Combat()
combatFire:setParameter(COMBAT_PARAM_TYPE, COMBAT_FIREDAMAGE)
combatFire:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_FIREATTACK)
combatFire:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_FIRE)
function onGetFormulaValuesFire(player, level, maglevel)
	return calcLightningDamage(player, level, maglevel)
end
function getChainValueFire(creature)
	return calcLightningChain(creature)
end
combatFire:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesFire")
combatFire:setCallback(CALLBACK_PARAM_CHAINVALUE, "getChainValueFire")

local combatDeath = Combat()
combatDeath:setParameter(COMBAT_PARAM_TYPE, COMBAT_DEATHDAMAGE)
combatDeath:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_MORTAREA)
combatDeath:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_SUDDENDEATH)
function onGetFormulaValuesDeath(player, level, maglevel)
	return calcLightningDamage(player, level, maglevel)
end
function getChainValueDeath(creature)
	return calcLightningChain(creature)
end
combatDeath:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValuesDeath")
combatDeath:setCallback(CALLBACK_PARAM_CHAINVALUE, "getChainValueDeath")

-- Dedicated Combat objects per element so async chain bounces never revert mid-chain
local combats = {
	[COMBAT_ENERGYDAMAGE] = combatEnergy,
	[COMBAT_FIREDAMAGE] = combatFire,
	[COMBAT_DEATHDAMAGE] = combatDeath,
}

local chainTokenSeq = 0
local CHAIN_ACTIVE_WINDOW_MS = 1000

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	local defaultCombat = combats[COMBAT_ENERGYDAMAGE]
	local player = creature and creature:getPlayer() or nil
	if not player or not StanceSystem or not StanceSystem.getActiveStance then
		return defaultCombat:execute(creature, var)
	end

	local stanceKey = StanceSystem.getActiveStance(player)
	if stanceKey ~= "flames" and stanceKey ~= "thunder" and stanceKey ~= "decay" then
		return defaultCombat:execute(creature, var)
	end

	local def = StanceSystem.Definitions and StanceSystem.Definitions[stanceKey] or nil
	if not def then
		return defaultCombat:execute(creature, var)
	end

	local pid = player:getId()
	local state = StanceSystem.ConversionState[pid]
	if not state or state.stance ~= stanceKey then
		state = { stance = stanceKey, armed = false }
		StanceSystem.ConversionState[pid] = state
	end

	chainTokenSeq = chainTokenSeq + 1
	local token = chainTokenSeq

	-- Natural Energy match (Master of Thunder): keep ActiveInstantSpell alive for all async bounces
	if def.element == COMBAT_ENERGYDAMAGE then
		StanceSystem.ActiveInstantSpell[pid] = {
			stance = stanceKey,
			converted = false,
			naturalElement = COMBAT_ENERGYDAMAGE,
			chainToken = token,
		}
		local ok = defaultCombat:execute(creature, var)
		if ok then
			state.armed = true
			addEvent(function()
				local cur = StanceSystem.ActiveInstantSpell[pid]
				if cur and cur.chainToken == token then
					StanceSystem.ActiveInstantSpell[pid] = nil
				end
			end, CHAIN_ACTIVE_WINDOW_MS)
		else
			StanceSystem.ActiveInstantSpell[pid] = nil
		end
		return ok
	end

	-- Armed conversion (Master of Flames / Master of Decay): use dedicated element Combat for all bounces
	if state.armed and combats[def.element] then
		local convCombat = combats[def.element]
		StanceSystem.ActiveInstantSpell[pid] = {
			stance = stanceKey,
			converted = true,
			naturalElement = COMBAT_ENERGYDAMAGE,
			chainToken = token,
		}
		local ok = convCombat:execute(creature, var)
		if ok then
			state.armed = false
			addEvent(function()
				local cur = StanceSystem.ActiveInstantSpell[pid]
				if cur and cur.chainToken == token then
					StanceSystem.ActiveInstantSpell[pid] = nil
				end
			end, CHAIN_ACTIVE_WINDOW_MS)
		else
			StanceSystem.ActiveInstantSpell[pid] = nil
		end
		return ok
	end

	return defaultCombat:execute(creature, var)
end

spell:group("attack", "special")
spell:id(149)
spell:name("Lightning")
spell:words("exori amp vis")
spell:castSound(SOUND_EFFECT_TYPE_SPELL_LIGHTNING)
spell:level(55)
spell:mana(60)
spell:isPremium(true)
spell:range(4)
spell:needCasterTargetOrDirection(true)
spell:blockWalls(true)
spell:cooldown(4 * 1000)
spell:groupCooldown(2 * 1000, 4 * 1000)
spell:needLearn(false)
spell:vocation("sorcerer;true", "master sorcerer;true")
spell:register()
