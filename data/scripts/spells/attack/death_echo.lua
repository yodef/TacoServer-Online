local function getDeathEchoGrade(player)
	if not player then
		return 0
	end
	return math.max(player:upgradeSpellsWOD("Death Echo"), player:upgradeSpellsWOD("Sap Strength"))
end

local combatInitial = Combat()
combatInitial:setParameter(COMBAT_PARAM_TYPE, COMBAT_DEATHDAMAGE)
combatInitial:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_MORTAREA)
combatInitial:setArea(createCombatArea(AREA_CIRCLE3X3))

function onGetFormulaValues(player, level, maglevel)
	local grade = getDeathEchoGrade(player)
	local mult = ((grade >= 2) and 1.12 or 1.0) * 0.70
	local min = ((level / 5) + (maglevel * 5.0) + 30) * mult
	local max = ((level / 5) + (maglevel * 7.5) + 50) * mult
	return -min, -max
end

combatInitial:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetFormulaValues")

local combatEcho = Combat()
combatEcho:setParameter(COMBAT_PARAM_TYPE, COMBAT_DEATHDAMAGE)
combatEcho:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_SMALLCLOUDS)
combatEcho:setArea(createCombatArea(AREA_CIRCLE3X3))

function onGetEchoFormulaValues(player, level, maglevel)
	local grade = getDeathEchoGrade(player)
	local mult = ((grade >= 2) and 1.12 or 1.0) * 0.70
	local min = (((level / 5) + (maglevel * 5.0) + 30) * 0.50) * mult
	local max = (((level / 5) + (maglevel * 7.5) + 50) * 0.50) * mult
	return -min, -max
end

combatEcho:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, "onGetEchoFormulaValues")

local function triggerEcho(playerId, pos, convStanceKey)
	local player = Player(playerId)
	if not player then
		return
	end

	local var = Variant(pos)
	local convDef = convStanceKey and StanceSystem and StanceSystem.Definitions and StanceSystem.Definitions[convStanceKey] or nil
	if convDef and StanceSystem.executeConvertedCombat then
		StanceSystem.executeConvertedCombat(player, combatEcho, var, COMBAT_DEATHDAMAGE, CONST_ME_SMALLCLOUDS, convStanceKey)
		pos:sendMagicEffect(convDef.areaEffect or convDef.effect or CONST_ME_MORTAREA)
	else
		combatEcho:execute(player, var)
		pos:sendMagicEffect(CONST_ME_MORTAREA)
	end
end

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	local player = creature:getPlayer()
	if not player then
		return false
	end

	local varNum = var:getNumber()
	local varPos = var:getPosition()
	local target = player:getTarget()
	local playerPos = player:getPosition()

	local targetCreature = nil
	local centerPos = nil

	local aimPos, aimCreature = _G.consumeTacoAimedSpellTarget and _G.consumeTacoAimedSpellTarget(player)
	if aimPos then
		centerPos = aimPos
		targetCreature = aimCreature
	elseif varNum and varNum > 0 and Creature(varNum) then
		targetCreature = Creature(varNum)
		centerPos = targetCreature:getPosition()
	elseif varPos and varPos.x and varPos.x > 0 and (varPos.x ~= playerPos.x or varPos.y ~= playerPos.y or varPos.z ~= playerPos.z) then
		centerPos = varPos
	elseif target and not target:isRemoved() and target:getHealth() > 0 then
		targetCreature = target
		centerPos = target:getPosition()
	elseif varPos and varPos.x and varPos.x > 0 then
		centerPos = varPos
	else
		centerPos = playerPos
	end

	if centerPos then
		if player:getPosition():getDistance(centerPos) > 7 then
			player:sendCancelMessage("Destination is out of reach.")
			player:getPosition():sendMagicEffect(CONST_ME_POFF)
			return false
		end
		if not player:canSee(centerPos) then
			player:sendCancelMessage("Creature is not reachable.")
			player:getPosition():sendMagicEffect(CONST_ME_POFF)
			return false
		end
	end

	var = Variant(centerPos)
	local ok, _, convStanceKey
	if StanceSystem and StanceSystem.executeSorcererSpell then
		ok, _, convStanceKey = StanceSystem.executeSorcererSpell(player, combatInitial, var, COMBAT_DEATHDAMAGE, CONST_ME_MORTAREA, nil, "area")
	else
		ok = combatInitial:execute(player, var)
	end
	if not ok then
		return false
	end

	-- Apply dynamic cooldown: Stage 1 = 4s (4000ms), Base = 6s (6000ms)
	local grade = getDeathEchoGrade(player)
	local cdMs = (grade >= 1) and 4000 or 6000
	local condition = Condition(CONDITION_SPELLCOOLDOWN, CONDITIONID_DEFAULT, 310)
	local rate = configManager.getFloat(configKeys.RATE_SPELL_COOLDOWN)
	if not rate or rate <= 0 then
		rate = 1.0
	end
	condition:setTicks(cdMs / rate)
	player:addCondition(condition)

	addEvent(triggerEcho, 1000, player:getId(), centerPos, convStanceKey)
	return true
end

spell:group("attack")
spell:id(310)
spell:name("Death Echo")
spell:words("exevo mort ora")
spell:castSound(SOUND_EFFECT_TYPE_SPELL_OR_RUNE)
spell:level(120)
spell:mana(150)
spell:isPremium(true)
spell:cooldown(1000) -- Dynamic cooldown calculated on cast (4s or 6s)
spell:groupCooldown(2 * 1000)
spell:vocation("sorcerer;true", "master sorcerer;true")
spell:register()
