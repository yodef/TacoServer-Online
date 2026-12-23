local function formulaFunction(player, level, maglevel)
	local min = (level / 5) + (maglevel * 1.8) + 11
	local max = (level / 5) + (maglevel * 3) + 19
	return -min, -max
end

function onGetFormulaValues(player, level, maglevel)
	return formulaFunction(player, level, maglevel)
end

function onGetFormulaValuesWOD(player, level, maglevel)
	return formulaFunction(player, level, maglevel)
end

local AREA_BEAM6_WIDE = {
	{ 1, 1, 1 },
	{ 1, 1, 1 },
	{ 1, 1, 1 },
	{ 1, 1, 1 },
	{ 1, 1, 1 },
	{ 1, 3, 1 },
}

local AREADIAGONAL_BEAM6_WIDE = {
	{ 1, 1, 0, 0, 0, 0 },
	{ 1, 1, 1, 0, 0, 0 },
	{ 0, 1, 1, 1, 0, 0 },
	{ 0, 0, 1, 1, 1, 0 },
	{ 0, 0, 0, 1, 1, 1 },
	{ 0, 0, 0, 0, 1, 3 },
}

local function createCombat(area, areaDiagonal, combatFunc)
	local initCombat = Combat()
	initCombat:setCallback(CALLBACK_PARAM_LEVELMAGICVALUE, combatFunc)
	initCombat:setParameter(COMBAT_PARAM_TYPE, COMBAT_ENERGYDAMAGE)
	initCombat:setParameter(COMBAT_PARAM_EFFECT, CONST_ME_ENERGYHIT)
	initCombat:setArea(createCombatArea(area, areaDiagonal))
	return initCombat
end

local combat = createCombat(AREA_BEAM5, AREADIAGONAL_BEAM5, "onGetFormulaValues")
local combatWOD = createCombat(AREA_BEAM6_WIDE, AREADIAGONAL_BEAM6_WIDE, "onGetFormulaValuesWOD")

local function hasBeamMastery(player)
	if not player then
		return false
	end
	if player:instantSkillWOD("Beam Mastery") then
		return true
	end
	if player:upgradeSpellsWOD("Energy Beam") > 0 or player:upgradeSpellsWOD("Beam Mastery") > 0 then
		return true
	end
	return false
end

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	local player = creature:getPlayer()
	if not creature or not player then
		return false
	end
	if hasBeamMastery(player) then
		return (StanceSystem and StanceSystem.executeSorcererSpell and select(1, StanceSystem.executeSorcererSpell(creature, combatWOD, var, COMBAT_ENERGYDAMAGE, CONST_ME_ENERGYHIT, nil, "wave")) or combatWOD:execute(creature, var))
	end
	return (StanceSystem and StanceSystem.executeSorcererSpell and select(1, StanceSystem.executeSorcererSpell(creature, combat, var, COMBAT_ENERGYDAMAGE, CONST_ME_ENERGYHIT, nil, "wave")) or combat:execute(creature, var))
end

spell:group("attack")
spell:id(22)
spell:name("Energy Beam")
spell:words("exevo vis lux")
spell:castSound(SOUND_EFFECT_TYPE_SPELL_ENERGY_BEAM)
spell:level(23)
spell:mana(40)
spell:isPremium(false)
spell:needDirection(true)
spell:blockWalls(true)
spell:cooldown(4 * 1000)
spell:groupCooldown(2 * 1000)

spell:vocation("sorcerer;true", "master sorcerer;true")
spell:register()
