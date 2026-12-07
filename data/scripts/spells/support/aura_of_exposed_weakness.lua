dofile(CORE_DIRECTORY .. "/scripts/spells/support/stances_lib.lua")

local spell = Spell("instant")

function spell.onCastSpell(creature, var)
	local player = creature:getPlayer()
	if not player then
		return false
	end
	return StanceSystem.toggleAura(player, "exposed-weakness", CONST_ME_MORTAREA)
end

spell:group("support", "crippling")
spell:id(323)
spell:name("Aura of Exposed Weakness")
spell:words("exori moe tempo")
spell:castSound(SOUND_EFFECT_TYPE_SPELL_EXPOSE_WEAKNESS)
spell:level(175)
spell:mana(1500)
spell:isPremium(true)
spell:isSelfTarget(true)
spell:isAggressive(false)
spell:cooldown(30 * 1000)
spell:groupCooldown(2 * 1000, 30 * 1000)
spell:vocation("sorcerer;true", "master sorcerer;true")
spell:register()
