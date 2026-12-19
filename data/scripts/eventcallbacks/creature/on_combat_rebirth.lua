dofile(CORE_DIRECTORY .. "/scripts/lib/rebirth_lib.lua")

local callback = EventCallback("CreatureOnCombatRebirth")

local function scaleValue(val, mult)
	if not tonumber(val) or val == 0 then
		return val
	end
	if val < 0 then
		return math.floor(val * mult)
	end
	return math.floor(val * mult)
end

function callback.creatureOnCombat(caster, target, damage)
	if not damage or not damage.primary then
		return
	end

	local pType = damage.primary.type
	if pType == COMBAT_NONE then
		return
	end

	-- 1. Outgoing Damage & Healing bonus from Caster's Rebirths
	if caster and caster:isPlayer() then
		local rb = caster:getRebirths()
		if rb > 0 then
			if pType == COMBAT_HEALING then
				local healMult = 1.0 + (rb * RebirthSystem.Config.healingPercentPerRebirth / 100.0)
				if damage.primary.value and damage.primary.value > 0 then
					damage.primary.value = scaleValue(damage.primary.value, healMult)
				end
				if damage.secondary and damage.secondary.type == COMBAT_HEALING and damage.secondary.value and damage.secondary.value > 0 then
					damage.secondary.value = scaleValue(damage.secondary.value, healMult)
				end
			else
				local dmgMult = 1.0 + (rb * RebirthSystem.Config.damagePercentPerRebirth / 100.0)
				if damage.primary.value and damage.primary.value < 0 then
					damage.primary.value = scaleValue(damage.primary.value, dmgMult)
				end
				if damage.secondary and damage.secondary.type ~= COMBAT_HEALING and damage.secondary.value and damage.secondary.value < 0 then
					damage.secondary.value = scaleValue(damage.secondary.value, dmgMult)
				end
			end
		end
	end

	-- 2. Incoming Damage Reduction bonus from Target's Rebirths (capped at 50%)
	if target and target:isPlayer() and caster ~= target and pType ~= COMBAT_HEALING then
		local rb = target:getRebirths()
		if rb > 0 then
			local protPct = math.min(rb * RebirthSystem.Config.damageReductionPerRebirth, RebirthSystem.Config.maxDamageReductionPercent)
			local protMult = 1.0 - (protPct / 100.0)
			if damage.primary.value and damage.primary.value < 0 then
				damage.primary.value = scaleValue(damage.primary.value, protMult)
			end
			if damage.secondary and damage.secondary.type ~= COMBAT_HEALING and damage.secondary.value and damage.secondary.value < 0 then
				damage.secondary.value = scaleValue(damage.secondary.value, protMult)
			end
		end
	end
end

callback:register()
