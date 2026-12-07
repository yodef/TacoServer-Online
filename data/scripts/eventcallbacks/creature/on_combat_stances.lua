dofile(CORE_DIRECTORY .. "/scripts/spells/support/stances_lib.lua")

local callback = EventCallback("CreatureOnCombatStances")

local function scaleDamageEntries(damage, mult)
	if damage.primary and tonumber(damage.primary.value) and damage.primary.value < 0 then
		damage.primary.value = math.floor(damage.primary.value * mult)
	end
	if damage.secondary and tonumber(damage.secondary.value) and damage.secondary.value < 0 then
		damage.secondary.value = math.floor(damage.secondary.value * mult)
	end
end

local function scaleHealingEntries(damage, mult)
	if damage.primary and damage.primary.type == COMBAT_HEALING and tonumber(damage.primary.value) and damage.primary.value > 0 then
		damage.primary.value = math.floor(damage.primary.value * mult)
	end
	if damage.secondary and damage.secondary.type == COMBAT_HEALING and tonumber(damage.secondary.value) and damage.secondary.value > 0 then
		damage.secondary.value = math.floor(damage.secondary.value * mult)
	end
end

local function applySorcererAuraDebuff(attacker, target, auraKey)
	if not target or not target:isMonster() then
		return
	end
	-- Do not debuff player summons
	local master = target:getMaster()
	if master and master:isPlayer() then
		return
	end

	local now = systemTime()
	local targetId = target:getId()
	local throttle = StanceSystem.AuraThrottle[targetId]
	if throttle and throttle.aura == auraKey and (now - throttle.time) < 3000 then
		return
	end
	StanceSystem.AuraThrottle[targetId] = { aura = auraKey, time = now }

	local condition = Condition(CONDITION_ATTRIBUTES, CONDITIONID_COMBAT, StanceSystem.SUBID_AURA_DEBUFF)
	condition:setParameter(CONDITION_PARAM_SUBID, StanceSystem.SUBID_AURA_DEBUFF)
	condition:setParameter(CONDITION_PARAM_TICKS, 16000)

	if auraKey == "exposed-weakness" then
		condition:setParameter(CONDITION_PARAM_BUFF_DAMAGERECEIVED, 108)
	elseif auraKey == "sapped-strength" then
		local debuffVal = 90
		if attacker.upgradeSpellsWOD and attacker:upgradeSpellsWOD("Sap Strength") == WHEEL_GRADE_UPGRADED then
			debuffVal = 80
		end
		condition:setParameter(CONDITION_PARAM_BUFF_DAMAGEDEALT, debuffVal)
	else
		return
	end

	if attacker.upgradeSpellsWOD then
		local drainGrade = attacker:upgradeSpellsWOD("Drain_Body_Spells")
		if drainGrade and drainGrade > 0 then
			condition:setParameter(CONDITION_PARAM_DRAIN_BODY, drainGrade)
		end
	end

	target:addCondition(condition)
end

function callback.creatureOnCombat(caster, target, damage)
	if not caster or not target or not damage or not damage.primary then
		return
	end

	local origType = damage.primary.type
	local origin = damage.origin

	-- =========================================================================
	-- 1. ATTACKER IS PLAYER
	-- =========================================================================
	local attackerPlayer = caster:getPlayer()
	if attackerPlayer then
		local stanceKey = StanceSystem.getActiveStance(attackerPlayer)

		-- A. SORCERER ELEMENTAL STANCES (flames / thunder / decay)
		if stanceKey == "flames" or stanceKey == "thunder" or stanceKey == "decay" then
			local def = StanceSystem.Definitions[stanceKey]
			if def and origin == ORIGIN_SPELL and origType ~= COMBAT_NONE and origType ~= COMBAT_HEALING then
				local pid = attackerPlayer:getId()
				local now = systemTime()
				local state = StanceSystem.ConversionState[pid]
				if not state or state.stance ~= stanceKey then
					state = { stance = stanceKey, armed = false, consumingUntil = 0, consumingOrigType = COMBAT_NONE }
					StanceSystem.ConversionState[pid] = state
				end

				-- 1) Passive bonus on NATURAL element spells
				if origType == def.element then
					if stanceKey == "flames" then
						-- Master of Flames: +4% base damage on natural Fire spells
						scaleDamageEntries(damage, 1.04)
					elseif stanceKey == "thunder" then
						-- Master of Thunder: +4% Critical Hit Chance on natural Energy spells
						if not damage.critical and math.random(100) <= 4 then
							damage.critical = true
							scaleDamageEntries(damage, 1.50)
							target:getPosition():sendMagicEffect(CONST_ME_CRITICAL_DAMAGE)
						end
					elseif stanceKey == "decay" then
						-- Master of Decay: +30% Critical Extra Damage on natural Death spells (1.5x -> 1.8x)
						if damage.critical then
							scaleDamageEntries(damage, 1.20)
						end
					end

					-- Arm conversion trigger for the next non-matching spell/rune
					state.armed = true
					state.consumingUntil = 0
					state.consumingOrigType = COMBAT_NONE
				else
					-- 2) Non-matching spell/rune: convert if armed OR part of the same AoE cast window
					local shouldConvert = false
					if state.consumingUntil > 0 and now <= state.consumingUntil and origType == state.consumingOrigType then
						shouldConvert = true
					elseif state.armed then
						state.armed = false
						state.consumingUntil = now + 50
						state.consumingOrigType = origType
						shouldConvert = true
					end

					if shouldConvert then
						damage.primary.type = def.element
						if damage.secondary and damage.secondary.type ~= COMBAT_NONE and damage.secondary.type ~= COMBAT_HEALING then
							damage.secondary.type = def.element
						end
						if def.effect then
							target:getPosition():sendMagicEffect(def.effect)
						end
					end
				end
			end

		-- B. DRUID ELEMENTAL SYNTHESIS (+10% of Magic Level for Ice & Earth spells)
		elseif stanceKey == "synthesis" then
			if origin == ORIGIN_SPELL and (origType == COMBAT_ICEDAMAGE or origType == COMBAT_EARTHDAMAGE) then
				local ml = math.max(1, attackerPlayer:getMagicLevel())
				local bonusML = math.floor(ml * 0.10)
				if bonusML > 0 then
					scaleDamageEntries(damage, (ml + bonusML) / ml)
				end
			end

		-- C. PALADIN DIVINE DEFIANCE (+6% Distance Skill as Holy & Healing ML)
		elseif stanceKey == "divine-defiance" or stanceKey == "radiant-evasion" then
			if origin == ORIGIN_SPELL and (origType == COMBAT_HOLYDAMAGE or origType == COMBAT_HEALING) then
				local dist = attackerPlayer:getSkillLevel(SKILL_DISTANCE)
				local bonusML = math.floor(dist * 0.06)
				if bonusML > 0 then
					local ml = math.max(1, attackerPlayer:getMagicLevel())
					local mult = (ml + bonusML) / ml
					if origType == COMBAT_HOLYDAMAGE then
						scaleDamageEntries(damage, mult)
					elseif origType == COMBAT_HEALING then
						scaleHealingEntries(damage, mult)
					end
				end
			end
		end

		-- D. SORCERER CRIPPLING AURAS (active simultaneously with Elemental Stance)
		local auraKey = StanceSystem.getActiveAura(attackerPlayer)
		if auraKey and origin ~= ORIGIN_CONDITION and origType ~= COMBAT_NONE and origType ~= COMBAT_HEALING then
			applySorcererAuraDebuff(attackerPlayer, target, auraKey)
		end
	end

	-- =========================================================================
	-- 2. TARGET IS PLAYER (Paladin Divine Defiance: 12% Ranged Dodge)
	-- =========================================================================
	local targetPlayer = target:getPlayer()
	if targetPlayer and caster ~= target and origin ~= ORIGIN_CONDITION and origType ~= COMBAT_NONE and origType ~= COMBAT_HEALING then
		local targetStance = StanceSystem.getActiveStance(targetPlayer)
		if targetStance == "divine-defiance" or targetStance == "radiant-evasion" then
			local cPos = caster:getPosition()
			local tPos = targetPlayer:getPosition()
			if cPos.z == tPos.z then
				local chebyshevDist = math.max(math.abs(cPos.x - tPos.x), math.abs(cPos.y - tPos.y))
				if chebyshevDist > 1 and math.random(100) <= 12 then
					damage.primary.value = 0
					if damage.secondary then
						damage.secondary.value = 0
					end
					tPos:sendMagicEffect(CONST_ME_POFF)
				end
			end
		end
	end
end

callback:register()
