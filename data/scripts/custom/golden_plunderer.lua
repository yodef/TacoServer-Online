-- TacoServer Golden Plunderer (Roaming Treasure Chest Event)
-- 0.5% chance on killing eligible Bestiary monsters (>= 1000 HP & >= 1000 base EXP)
-- to spawn a fleeing Golden Plunderer (45s escape timer) with rich loot & special rolls.

GoldenPlunderer = GoldenPlunderer or {}

GoldenPlunderer.Config = {
	monsterName = "Golden Plunderer",
	spawnChancePermille = 5,          -- 5 / 1000 = 0.5%
	minMonsterHealth = 1000,
	minMonsterExperience = 1000,
	playerCooldownSeconds = 300,      -- 5 minutes per player
	escapeSeconds = 45,               -- Escapes after 45s if not defeated
	dustMin = 15,
	dustMax = 30,
	imbuementScrollChance = 25,       -- 25% -> random Powerful Imbuement Scroll (51444..51467)
	surpriseCubeChance = 15,          -- 15% -> 1x BossWar Surprise Cube (23488)
	wheelScrollChance = 5,            -- 5%  -> random Wheel of Destiny Promotion Scroll (43946..43950)
	partyShareDistance = 30,
}

GoldenPlunderer.active = GoldenPlunderer.active or {}
GoldenPlunderer.playerCooldowns = GoldenPlunderer.playerCooldowns or {}

local wheelScrollPool = {
	{ id = 43946, name = "abridged promotion scroll", weight = 35 },
	{ id = 43947, name = "basic promotion scroll", weight = 28 },
	{ id = 43948, name = "revised promotion scroll", weight = 19 },
	{ id = 43949, name = "extended promotion scroll", weight = 12 },
	{ id = 43950, name = "advanced promotion scroll", weight = 6 },
}

local function pickWeighted(pool)
	local total = 0
	for _, e in ipairs(pool) do total = total + (e.weight or 1) end
	local r = math.random(1, total)
	local acc = 0
	for _, e in ipairs(pool) do
		acc = acc + (e.weight or 1)
		if r <= acc then return e end
	end
	return pool[#pool]
end

local function sendOrangeTextAt(pos, text)
	local spectators = Game.getSpectators(pos, false, true, 9, 9, 7, 7)
	if not spectators then
		return
	end
	for _, spectator in ipairs(spectators) do
		spectator:say(text, TALKTYPE_MONSTER_SAY, false, spectator, pos)
	end
end

local function spawnGoldenPlunderer(pos)
	local monster = Game.createMonster(GoldenPlunderer.Config.monsterName, pos, true, true)
	if not monster then
		return false
	end

	local mid = monster:getId()
	local spawnPos = monster:getPosition()
	GoldenPlunderer.active[mid] = true
	monster:registerEvent("GoldenPlundererDeath")

	spawnPos:sendMagicEffect(CONST_ME_SPARKLING)
	spawnPos:sendMagicEffect(CONST_ME_HOLYAREA)
	spawnPos:sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	sendOrangeTextAt(spawnPos, "A Golden Plunderer appeared! Catch it before it escapes!")

	-- Schedule 15s warning and 45s escape
	addEvent(function(id)
		if not GoldenPlunderer.active[id] then return end
		local m = Monster(id)
		if m and not m:isRemoved() then
			local p = m:getPosition()
			sendOrangeTextAt(p, "Golden Plunderer is about to escape! (15s left)")
			p:sendMagicEffect(CONST_ME_YELLOW_ENERGY_SPARK)
		end
	end, math.max(1, GoldenPlunderer.Config.escapeSeconds - 15) * 1000, mid)

	addEvent(function(id)
		if not GoldenPlunderer.active[id] then return end
		GoldenPlunderer.active[id] = nil
		local m = Monster(id)
		if m and not m:isRemoved() then
			local p = m:getPosition()
			sendOrangeTextAt(p, "The Golden Plunderer escaped!")
			p:sendMagicEffect(CONST_ME_POFF)
			m:remove()
		end
	end, GoldenPlunderer.Config.escapeSeconds * 1000, mid)

	return true
end

-- =============================================================================
-- 1. DEATH EVENT: BONUS DUSTS & SPECIAL TREASURE ROLLS
-- =============================================================================
local plundererDeath = CreatureEvent("GoldenPlundererDeath")
plundererDeath:type("death")

function plundererDeath.onDeath(creature, corpse, killer, mostDamageKiller, unjustified, mostDamageUnjustified)
	if not creature then
		return true
	end

	local mid = creature:getId()
	GoldenPlunderer.active[mid] = nil
	local cfg = GoldenPlunderer.Config
	local deathPos = creature:getPosition()
	deathPos:sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	deathPos:sendMagicEffect(CONST_ME_SPARKLING)

	local bonusDrops = {}
	if corpse and corpse:isContainer() then
		-- 25%: Random Powerful Imbuement Scroll (51444..51467)
		if math.random(100) <= cfg.imbuementScrollChance then
			local scrollId = math.random(51444, 51467)
			if corpse:addItem(scrollId, 1) then
				local it = ItemType(scrollId)
				table.insert(bonusDrops, it and it:getName() or "powerful imbuement scroll")
			end
		end
		-- 15%: BossWar Surprise Cube (23488)
		if math.random(100) <= cfg.surpriseCubeChance then
			if corpse:addItem(23488, 1) then
				table.insert(bonusDrops, "surprise cube")
			end
		end
		-- 5%: Wheel of Destiny Promotion Scroll (43946..43950)
		if math.random(100) <= cfg.wheelScrollChance then
			local ws = pickWeighted(wheelScrollPool)
			if ws and corpse:addItem(ws.id, 1) then
				table.insert(bonusDrops, ws.name)
			end
		end
	end

	-- Resolve killer / shared party recipients for Forge Dusts
	local killerPlayer = nil
	if killer then
		if killer:isPlayer() then killerPlayer = killer
		elseif killer:getMaster() and killer:getMaster():isPlayer() then killerPlayer = killer:getMaster() end
	end
	if not killerPlayer and mostDamageKiller then
		if mostDamageKiller:isPlayer() then killerPlayer = mostDamageKiller
		elseif mostDamageKiller:getMaster() and mostDamageKiller:getMaster():isPlayer() then killerPlayer = mostDamageKiller:getMaster() end
	end

	if not killerPlayer then
		return true
	end

	local recipients = {}
	local seen = {}
	local party = killerPlayer:getParty()
	if party and party:isSharedExperienceActive() then
		local leader = party:getLeader()
		if leader and not seen[leader:getGuid()] then
			local lp = leader:getPosition()
			if lp.z == deathPos.z and lp:getDistance(deathPos) <= cfg.partyShareDistance then
				table.insert(recipients, leader)
				seen[leader:getGuid()] = true
			end
		end
		for _, member in pairs(party:getMembers() or {}) do
			if member and not seen[member:getGuid()] then
				local mp = member:getPosition()
				if mp.z == deathPos.z and mp:getDistance(deathPos) <= cfg.partyShareDistance then
					table.insert(recipients, member)
					seen[member:getGuid()] = true
				end
			end
		end
	end
	if not seen[killerPlayer:getGuid()] then
		table.insert(recipients, killerPlayer)
	end

	local bonusText = #bonusDrops > 0 and (" Special drop in corpse: " .. table.concat(bonusDrops, ", ") .. "!") or ""
	for _, p in ipairs(recipients) do
		local dustGain = math.random(cfg.dustMin, cfg.dustMax)
		local curDust = p:getForgeDusts()
		local maxDust = p:getForgeDustLevel()
		local added = math.max(0, math.min(dustGain, maxDust - curDust))
		if added > 0 then
			p:addForgeDusts(added)
		end
		p:sendTextMessage(
			MESSAGE_EVENT_ADVANCE,
			string.format("[Golden Plunderer] Defeated! +%d Forge Dusts (%d/%d).%s", added, p:getForgeDusts(), maxDust, bonusText)
		)
	end

	return true
end

plundererDeath:register()

-- =============================================================================
-- 2. KILL EVENT: 0.5% CHANCE TO SPAWN GOLDEN PLUNDERER
-- =============================================================================
local plundererKill = CreatureEvent("GoldenPlundererKill")
plundererKill:type("kill")

function plundererKill.onKill(player, target, lastHit)
	if not player or not target or not target:isMonster() then
		return true
	end

	if target:getMaster() ~= nil then
		return true
	end

	-- Don't chain from itself or from Echo Raid creatures
	local tid = target:getId()
	if GoldenPlunderer.active[tid] or (EchoRaids and EchoRaids.spawnedMonsters and EchoRaids.spawnedMonsters[tid]) then
		return true
	end

	local mType = target:getType()
	if not mType or mType:isRewardBoss() or mType:raceId() <= 0 then
		return true
	end
	if mType:maxHealth() < GoldenPlunderer.Config.minMonsterHealth or mType:experience() < GoldenPlunderer.Config.minMonsterExperience then
		return true
	end

	local pos = target:getPosition()
	local tile = Tile(pos)
	if not tile or tile:hasFlag(TILESTATE_PROTECTIONZONE) or tile:hasFlag(TILESTATE_HOUSE) or tile:hasFlag(TILESTATE_NOLOGOUT) then
		return true
	end

	local now = os.time()
	local guid = player:getGuid()
	if now < (GoldenPlunderer.playerCooldowns[guid] or 0) then
		return true
	end

	if math.random(1000) > GoldenPlunderer.Config.spawnChancePermille then
		return true
	end

	GoldenPlunderer.playerCooldowns[guid] = now + GoldenPlunderer.Config.playerCooldownSeconds
	local spawnPos = Position(pos.x, pos.y, pos.z)
	addEvent(function(p)
		spawnGoldenPlunderer(p)
	end, 100, spawnPos)
	return true
end

plundererKill:register()

-- =============================================================================
-- 3. GOD COMMAND: !plunderer
-- =============================================================================
local plundererCmd = TalkAction("!plunderer", "/plunderer")

function plundererCmd.onSay(player, words, param)
	local pos = player:getPosition()
	local frontPos = Position(pos.x, pos.y, pos.z)
	frontPos:getNextPosition(player:getDirection(), 1)
	local tile = Tile(frontPos)
	local spawnPos = (tile and tile:getGround() and not tile:hasProperty(CONST_PROP_IMMOVABLEBLOCKSOLID)) and frontPos or pos
	local spawnTile = Tile(spawnPos)
	if spawnTile and spawnTile:hasFlag(TILESTATE_PROTECTIONZONE) then
		player:sendCancelMessage("Step outside Protection Zone first to spawn a Golden Plunderer.")
		return true
	end

	if not spawnGoldenPlunderer(spawnPos) then
		player:sendCancelMessage("Failed to spawn Golden Plunderer.")
	end
	return true
end

plundererCmd:separator(" ")
plundererCmd:groupType("god")
plundererCmd:register()

-- =============================================================================
-- 4. AUTO-REGISTER ON LOGIN
-- =============================================================================
local plundererLogin = CreatureEvent("GoldenPlundererLogin")
plundererLogin:type("login")

function plundererLogin.onLogin(player)
	player:registerEvent("GoldenPlundererKill")
	return true
end

plundererLogin:register()

if Game and Game.getPlayers then
	for _, onlinePlayer in ipairs(Game.getPlayers()) do
		onlinePlayer:registerEvent("GoldenPlundererKill")
	end
end
