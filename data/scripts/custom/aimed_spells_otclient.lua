-- ExtendedOpcode 213: Aimed Spell Targeting (Target / Cursor / Crosshair / Self) for OTClient Redemption
local OPCODE_AIMED_SPELL = 213

_G.TacoAimedSpellTarget = _G.TacoAimedSpellTarget or {}

function _G.consumeTacoAimedSpellTarget(player)
	if not player then
		return nil, nil
	end
	local pid = player:getId()
	local data = _G.TacoAimedSpellTarget[pid]
	if not data then
		return nil, nil
	end
	_G.TacoAimedSpellTarget[pid] = nil
	if (os.time() * 1000) > (data.expires or 0) then
		return nil, nil
	end
	if data.selfCast then
		return player:getPosition(), player
	end
	if data.targetId and data.targetId > 0 then
		local c = Creature(data.targetId)
		if c and not c:isRemoved() and c:getHealth() > 0 then
			return c:getPosition(), c
		end
	end
	if data.x and data.x > 0 and data.y and data.y > 0 then
		return Position(data.x, data.y, data.z), nil
	end
	return nil, nil
end

local aimedSpellEvent = CreatureEvent("AimedSpellsOTClient")
function aimedSpellEvent.onExtendedOpcode(player, opcode, buffer)
	if opcode ~= OPCODE_AIMED_SPELL then
		return
	end
	if not buffer or buffer == "" then
		return
	end
	local pid = player:getId()
	if buffer == "self" then
		_G.TacoAimedSpellTarget[pid] = {
			selfCast = true,
			expires = (os.time() * 1000) + 2000,
		}
		return
	end
	local x, y, z, tid = buffer:match("^(%d+),(%d+),(%d+),(%d+)$")
	if x then
		_G.TacoAimedSpellTarget[pid] = {
			x = tonumber(x) or 0,
			y = tonumber(y) or 0,
			z = tonumber(z) or 0,
			targetId = tonumber(tid) or 0,
			selfCast = false,
			expires = (os.time() * 1000) + 2000,
		}
	end
end
aimedSpellEvent:register()

local aimedSpellLogin = CreatureEvent("AimedSpellsOTClientLogin")
function aimedSpellLogin.onLogin(player)
	player:registerEvent("AimedSpellsOTClient")
	return true
end
aimedSpellLogin:register()
